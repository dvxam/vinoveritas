# -*- coding: utf-8 -*-
from __future__ import annotations

DOCUMENTATION = r"""
name: proof
type: stdout
short_description: Record read-only verification commands, outputs and verdicts as report proofs
description:
  - Formats Ansible verification runs as a deterministic terminal transcript paired with assertion verdicts.
  - Hides empty plays, fact gathering, include plumbing and secrets so outputs can be embedded directly in reports.
options:
  max_lines:
    description: Maximum number of output lines per command (0 means unlimited).
    type: int
    default: 0
    env:
      - name: ANSIBLE_PROOF_MAX_LINES
"""

import base64
from datetime import datetime, timezone
import json
import os
import re
import shlex
from typing import Any

from ansible import context
from ansible.plugins.callback import CallbackBase

PLUMBING_ACTIONS = frozenset({
    "gather_facts",
    "ansible.builtin.gather_facts",
    "setup",
    "ansible.builtin.setup",
    "include_role",
    "ansible.builtin.include_role",
    "import_role",
    "ansible.builtin.import_role",
    "include_tasks",
    "ansible.builtin.include_tasks",
    "import_tasks",
    "ansible.builtin.import_tasks",
    "set_fact",
    "ansible.builtin.set_fact",
    "meta",
    "ansible.builtin.meta",
})

COMMAND_ACTIONS = frozenset({
    "command",
    "ansible.builtin.command",
    "shell",
    "ansible.builtin.shell",
    "raw",
    "ansible.builtin.raw",
})

ASSERT_ACTIONS = frozenset({
    "assert",
    "ansible.builtin.assert",
})

SYSTEMD_ACTIONS = frozenset({
    "systemd",
    "ansible.builtin.systemd",
    "systemd_service",
    "ansible.builtin.systemd_service",
    "service",
    "ansible.builtin.service",
})

STAT_ACTIONS = frozenset({
    "stat",
    "ansible.builtin.stat",
})

SLURP_ACTIONS = frozenset({
    "slurp",
    "ansible.builtin.slurp",
})

URI_ACTIONS = frozenset({
    "uri",
    "ansible.builtin.uri",
})

SERVICE_FACTS_ACTIONS = frozenset({
    "service_facts",
    "ansible.builtin.service_facts",
})

SSHD_RELEVANT_RE = re.compile(
    r"^(listenaddress|port|passwordauthentication|kbdinteractiveauthentication|"
    r"pubkeyauthentication|permitrootlogin|allowusers|allowgroups|x11forwarding)\s",
    re.IGNORECASE,
)

LOCALE_RELEVANT_RE = re.compile(r"^(C|POSIX|en_US|fr_FR)", re.IGNORECASE)

SENSITIVE_KEYS = frozenset({"password", "token", "auth", "secret", "authorization", "psk"})

BAR = "=" * 72


def _short_action(action: str | None) -> str:
    return (action or "").strip()


def _human_size(num: int) -> str:
    value = float(num)
    for unit in ("B", "KiB", "MiB", "GiB", "TiB"):
        if value < 1024 or unit == "TiB":
            return f"{int(value)} {unit}" if unit == "B" else f"{value:.1f} {unit}"
        value /= 1024
    return f"{num} B"


def _strip_role_prefix(task_name: str, role_name: str | None) -> str:
    if role_name and task_name.startswith(f"{role_name} : "):
        return task_name[len(role_name) + 3 :]
    return task_name


def _format_cmd(res: dict[str, Any]) -> str:
    cmd = res.get("cmd")
    if isinstance(cmd, list):
        return shlex.join(str(part) for part in cmd)
    if isinstance(cmd, str) and cmd.strip():
        return cmd.strip()
    args = res.get("invocation", {}).get("module_args", {})
    if isinstance(args, dict):
        if isinstance(args.get("argv"), list):
            return shlex.join(str(part) for part in args["argv"])
        raw = args.get("_raw_params")
        if isinstance(raw, str) and raw.strip():
            return raw.strip()
    return "(command)"


def _indent_command(cmd_str: str, rc: int) -> list[str]:
    suffix = f"   # rc={rc}" if rc != 0 else ""
    lines = cmd_str.splitlines()
    if not lines:
        return [f"$ (command){suffix}"]
    out = [f"$ {lines[0]}{suffix if len(lines) == 1 else ''}"]
    for idx, line in enumerate(lines[1:], start=1):
        end = suffix if idx == len(lines) - 1 else ""
        out.append(f"  {line}{end}")
    return out


def _is_censored(res: dict[str, Any]) -> bool:
    if res.get("_ansible_no_log"):
        return True
    if "censored" in res:
        return True
    return False


def _filter_and_truncate(
    text: str,
    cmd_str: str,
    task_filter: str | None,
    max_lines: int,
) -> list[str]:
    if not text:
        return []

    raw_lines = text.splitlines()
    lines = raw_lines
    note: str | None = None

    if task_filter:
        rx = re.compile(task_filter)
        lines = [line for line in raw_lines if rx.search(line)]
        note = f"# (filtered: {len(lines)}/{len(raw_lines)} lines matching /{task_filter}/)"
    elif cmd_str.strip() == "sshd -T":
        lines = [line for line in raw_lines if SSHD_RELEVANT_RE.search(line)]
        note = f"# (filtered: {len(lines)}/{len(raw_lines)} security directives from sshd -T)"
    elif cmd_str.strip() == "locale -a" and len(raw_lines) > 15:
        lines = [line for line in raw_lines if LOCALE_RELEVANT_RE.search(line)]
        note = f"# (filtered: {len(lines)}/{len(raw_lines)} relevant locales)"
    elif cmd_str.strip() == "cockpit-bridge --packages":
        try:
            data = json.loads(text)
            if isinstance(data, dict):
                names = sorted(data.keys())
                lines = [f"packages ({len(names)}): {', '.join(names)}"]
        except ValueError:
            pass
    elif cmd_str.strip().endswith("/share-rights"):
        formatted = _format_share_rights_json(text)
        if formatted is not None:
            lines = formatted

    if max_lines > 0 and len(lines) > max_lines:
        extra = len(lines) - max_lines
        lines = lines[:max_lines]
        lines.append(f"... (+{extra} lines truncated; see full output in annex)")
    elif note:
        lines.append(note)

    return lines


def _format_share_rights_json(text: str) -> list[str] | None:
    try:
        data = json.loads(text)
    except ValueError:
        return None
    shares = data.get("shares") if isinstance(data, dict) else None
    if not isinstance(shares, list):
        return None
    out: list[str] = []
    for share in shares:
        if not isinstance(share, dict):
            continue
        name = share.get("name", "?")
        rights = share.get("rights", {})
        if not isinstance(rights, dict):
            continue
        rw = sorted(u for u, info in rights.items() if isinstance(info, dict) and info.get("level") == "rw")
        ro = sorted(u for u, info in rights.items() if isinstance(info, dict) and info.get("level") == "ro")
        parts = []
        if rw:
            parts.append(f"rw=[{', '.join(rw)}]")
        if ro:
            parts.append(f"ro=[{', '.join(ro)}]")
        out.append(f"{name}: {' | '.join(parts) if parts else '(none)'}")
    return out or None


def _format_command_item(res: dict[str, Any], task_filter: str | None, max_lines: int) -> tuple[list[str], bool]:
    if _is_censored(res):
        return ["$ [redacted]"], False

    cmd_str = _format_cmd(res)
    rc = int(res.get("rc", 0))
    stdout = (res.get("stdout") or "").rstrip("\n")
    stderr = (res.get("stderr") or "").rstrip("\n")

    lines = _indent_command(cmd_str, rc)

    out_lines = _filter_and_truncate(stdout, cmd_str, task_filter, max_lines)
    err_lines = stderr.splitlines() if stderr else []
    if max_lines > 0 and len(err_lines) > max_lines:
        extra = len(err_lines) - max_lines
        err_lines = err_lines[:max_lines] + [f"... (+{extra} stderr lines truncated)"]

    combined = out_lines + err_lines
    if combined:
        lines.extend(combined)
    elif rc == 0:
        lines.append("(no output)")

    is_multiline = len(combined) > 1 or "\n" in cmd_str
    return lines, is_multiline


def _format_systemd_item(res: dict[str, Any]) -> str:
    if _is_censored(res):
        return "[systemd] [redacted]"
    name = res.get("name") or res.get("item") or "?"
    status = res.get("status")
    if isinstance(status, dict):
        active = status.get("ActiveState", "unknown")
        sub = status.get("SubState", "")
        enabled = status.get("UnitFileState", "")
        detail = f"{active} ({sub})" if sub else active
        if enabled:
            detail += f", {enabled}"
        return f"[systemd] {name}: {detail}"
    state = res.get("state", "ok")
    return f"[systemd] {name}: {state}"


def _format_stat_item(res: dict[str, Any]) -> str:
    if _is_censored(res):
        return "[stat] [redacted]"
    st = res.get("stat") or {}
    path = st.get("path") or res.get("invocation", {}).get("module_args", {}).get("path") or "?"
    if not st.get("exists"):
        return f"[stat] {path} -> absent"
    kind = "file"
    if st.get("isdir"):
        kind = "dir"
    elif st.get("ischr"):
        kind = "char-device"
    elif st.get("isblk"):
        kind = "block-device"
    elif st.get("islnk"):
        kind = "symlink"
    parts = [kind]
    if st.get("mode") is not None:
        parts.append(f"mode={st['mode']}")
    owner = st.get("pw_name")
    group = st.get("gr_name")
    if owner or group:
        parts.append(f"owner={owner or '?'}:{group or '?'}")
    if kind == "file" and isinstance(st.get("size"), int):
        parts.append(f"size={_human_size(st['size'])}")
    return f"[stat] {path} -> {', '.join(parts)}"


def _format_slurp(res: dict[str, Any], max_lines: int) -> list[str]:
    if _is_censored(res):
        return ["[file] [redacted]"]
    src = res.get("source") or res.get("invocation", {}).get("module_args", {}).get("src") or "?"
    content = res.get("content", "")
    encoding = res.get("encoding", "")
    lines = [f"[file] {src}"]
    if encoding == "base64" and isinstance(content, str):
        try:
            decoded = base64.b64decode(content).decode("utf-8", errors="replace").rstrip("\n")
        except Exception:
            lines.append("(binary content)")
            return lines
    else:
        decoded = str(content).rstrip("\n")
    body = decoded.splitlines()
    if max_lines > 0 and len(body) > max_lines:
        extra = len(body) - max_lines
        body = body[:max_lines] + [f"... (+{extra} lines truncated)"]
    lines.extend(body)
    return lines


def _format_uri(res: dict[str, Any], max_lines: int) -> list[str]:
    if _is_censored(res):
        return []
    args = res.get("invocation", {}).get("module_args", {})
    if not isinstance(args, dict):
        args = {}
    method = str(args.get("method", "GET")).upper()
    url = str(res.get("url") or args.get("url") or "?")
    status = res.get("status", "?")

    body = args.get("body")
    rpc_method = body.get("method") if isinstance(body, dict) else None
    header = f"[http] {method} {url}"
    if rpc_method:
        header += f" (jsonrpc: {rpc_method})"
    header += f" -> HTTP {status}"

    lines = [header]
    payload = res.get("json")
    if isinstance(payload, dict):
        if "error" in payload:
            err = payload["error"]
            if isinstance(err, dict):
                code = err.get("code", "")
                msg = err.get("message", "")
                data = err.get("data", "")
                detail = " ".join(str(p) for p in (code, msg, data) if p)
                lines.append(f"error: {detail}")
            else:
                lines.append(f"error: {err}")
        elif "result" in payload:
            result = payload["result"]
            if rpc_method == "user.login":
                lines.append("[session token redacted]")
            elif isinstance(result, list):
                formatted = _format_jsonrpc_list(result)
                if max_lines > 0 and len(formatted) > max_lines:
                    extra = len(formatted) - max_lines
                    formatted = formatted[:max_lines] + [f"... (+{extra} items truncated)"]
                lines.extend(formatted)
            elif isinstance(result, dict):
                safe = {k: v for k, v in result.items() if k.lower() not in SENSITIVE_KEYS}
                lines.append(json.dumps(safe, ensure_ascii=False))
    return lines


def _format_jsonrpc_list(items: list[Any]) -> list[str]:
    out: list[str] = []
    for entry in items:
        if not isinstance(entry, dict):
            out.append(str(entry))
            continue
        if "hosts" in entry and "key_" in entry:
            host = entry["hosts"][0].get("host", "?") if entry.get("hosts") else "?"
            key = entry.get("key_", "?")
            val = entry.get("lastvalue", "")
            state = entry.get("state", "?")
            err = entry.get("error")
            line = f"{host} {key} = {val} (state={state})"
            if err:
                line += f" error={err}"
            out.append(line)
        elif "host" in entry:
            host = entry["host"]
            rest = [
                f"{k}={v}"
                for k, v in entry.items()
                if k != "host" and k.lower() not in SENSITIVE_KEYS
            ]
            out.append(f"{host}: {' '.join(rest)}")
        else:
            safe = {k: v for k, v in entry.items() if k.lower() not in SENSITIVE_KEYS}
            out.append(json.dumps(safe, ensure_ascii=False))
    return sorted(out)


def _item_label(entry: dict[str, Any]) -> str:
    label = entry.get("_ansible_item_label")
    if label is not None and not isinstance(label, (dict, list)):
        return str(label)
    item = entry.get("item")
    if isinstance(item, dict):
        for key in ("name", "login", "link", "id", "key", "host"):
            if key in item:
                return str(item[key])
    return str(item) if item is not None else "?"


class CallbackModule(CallbackBase):
    CALLBACK_VERSION = 2.0
    CALLBACK_TYPE = "stdout"
    CALLBACK_NAME = "proof"
    CALLBACK_NEEDS_ENABLED = False

    def __init__(self) -> None:
        super().__init__()
        self._playbook_name: str = ""
        self._started_at: str = ""
        self._current_play: Any = None
        self._play_header_printed: bool = False
        self._play_hosts: list[str] = []
        self._current_task: Any = None
        self._task_buffer: dict[str, tuple[str, dict[str, Any]]] = {}
        self._stats_checks: dict[str, int] = {}
        self._stats_assertions: dict[str, int] = {}
        self._stats_failures: dict[str, int] = {}
        self._max_lines: int = 0

    def set_options(self, task_keys=None, var_options=None, direct=None) -> None:
        super().set_options(task_keys=task_keys, var_options=var_options, direct=direct)
        try:
            self._max_lines = int(self.get_option("max_lines") or 0)
        except Exception:
            self._max_lines = int(os.environ.get("ANSIBLE_PROOF_MAX_LINES", "0") or 0)

    def _emit(self, line: str = "") -> None:
        self._display.display(line)

    def _ensure_play_header(self, host_name: str, host_vars: dict[str, Any] | None = None) -> None:
        if self._play_header_printed or self._current_play is None:
            return
        self._play_header_printed = True
        play_name = self._current_play.get_name().strip()
        hosts_label = ", ".join(self._play_hosts) if self._play_hosts else host_name
        self._emit(BAR)
        self._emit(f"PROOF : {play_name}")
        if self._playbook_name:
            self._emit(f"Source: {self._playbook_name} (--tags {','.join(context.CLIARGS.get('tags') or ['all'])})")
        self._emit(f"Target: {hosts_label}")
        self._emit(f"Date  : {self._started_at}")
        self._emit(BAR)

    def _flush_task(self) -> None:
        if not self._task_buffer or self._current_task is None:
            self._task_buffer.clear()
            return

        task = self._current_task
        action = _short_action(task.action)
        role_name = task._role.get_name() if getattr(task, "_role", None) else None
        raw_name = task.get_name().strip()
        title = _strip_role_prefix(raw_name, role_name)
        prefix = f"[{role_name}] " if role_name else ""

        task_vars = getattr(task, "vars", None) or {}
        task_filter = task_vars.get("proof_filter") if isinstance(task_vars, dict) else None
        task_max = task_vars.get("proof_max_lines") if isinstance(task_vars, dict) else None
        max_lines = int(task_max) if task_max is not None else self._max_lines

        sorted_hosts = sorted(self._task_buffer.keys())
        multi_host = len(sorted_hosts) > 1 or len(self._play_hosts) > 1

        if action in ASSERT_ACTIONS:
            self._flush_assert(title, sorted_hosts, multi_host)
        else:
            rendered_per_host: list[tuple[str, str, list[str]]] = []
            for host_name in sorted_hosts:
                status, res = self._task_buffer[host_name]
                body = self._render_non_assert(action, status, res, task_filter, max_lines)
                if body:
                    rendered_per_host.append((host_name, status, body))

            if rendered_per_host:
                self._ensure_play_header(sorted_hosts[0])
                self._emit("")
                self._emit(f"--- {prefix}{title} ---")
                for idx, (host_name, _status, body) in enumerate(rendered_per_host):
                    if multi_host:
                        if idx > 0:
                            self._emit("")
                        self._emit(f"[{host_name}]")
                    for line in body:
                        self._emit(line)

        self._task_buffer.clear()

    def _flush_assert(self, title: str, sorted_hosts: list[str], multi_host: bool) -> None:
        self._ensure_play_header(sorted_hosts[0])
        all_ok_simple = (
            multi_host
            and all(self._task_buffer[h][0] == "ok" for h in sorted_hosts)
            and all("results" not in self._task_buffer[h][1] for h in sorted_hosts)
        )
        if all_ok_simple:
            for h in sorted_hosts:
                self._stats_assertions[h] = self._stats_assertions.get(h, 0) + 1
            self._emit(f"[OK] {title} ({', '.join(sorted_hosts)})")
            return

        for host_name in sorted_hosts:
            status, res = self._task_buffer[host_name]
            host_tag = f"[{host_name}] " if multi_host else ""
            if status == "unreachable":
                self._stats_failures[host_name] = self._stats_failures.get(host_name, 0) + 1
                msg = res.get("msg", "unreachable")
                self._emit(f"[UNREACHABLE] {host_tag}{title}: {msg}")
                continue

            if "results" in res and isinstance(res["results"], list):
                items = [entry for entry in res["results"] if not entry.get("skipped")]
                failed = [entry for entry in items if entry.get("failed")]
                if failed:
                    self._stats_failures[host_name] = self._stats_failures.get(host_name, 0) + len(failed)
                    self._emit(f"[FAIL] {host_tag}{title} ({len(failed)}/{len(items)} failed)")
                    for entry in failed:
                        lbl = _item_label(entry)
                        msg = str(entry.get("msg", "")).strip()
                        self._emit(f"  - {lbl}: {msg}")
                else:
                    self._stats_assertions[host_name] = self._stats_assertions.get(host_name, 0) + 1
                    labels = [_item_label(entry) for entry in items]
                    if labels and len(labels) <= 6 and sum(len(x) for x in labels) <= 72:
                        self._emit(f"[OK] {host_tag}{title} ({', '.join(labels)})")
                    else:
                        self._emit(f"[OK] {host_tag}{title} ({len(items)} items)")
            else:
                if status == "failed":
                    self._stats_failures[host_name] = self._stats_failures.get(host_name, 0) + 1
                    msg = str(res.get("msg", "")).strip()
                    self._emit(f"[FAIL] {host_tag}{title}")
                    if msg:
                        for line in msg.splitlines():
                            self._emit(f"  {line}")
                else:
                    self._stats_assertions[host_name] = self._stats_assertions.get(host_name, 0) + 1
                    self._emit(f"[OK] {host_tag}{title}")

    def _render_non_assert(
        self,
        action: str,
        status: str,
        res: dict[str, Any],
        task_filter: str | None,
        max_lines: int,
    ) -> list[str]:
        if status == "unreachable":
            return [f"[UNREACHABLE] {res.get('msg', 'host unreachable')}"]

        if action in SERVICE_FACTS_ACTIONS:
            services = res.get("ansible_facts", {}).get("services", {})
            return [f"[systemd] read service inventory ({len(services)} units)"]

        if action in COMMAND_ACTIONS:
            if "results" in res and isinstance(res["results"], list):
                out: list[str] = []
                blocks: list[tuple[list[str], bool]] = []
                for entry in res["results"]:
                    if entry.get("skipped"):
                        continue
                    blocks.append(_format_command_item(entry, task_filter, max_lines))
                any_multi = any(m for _, m in blocks)
                for idx, (lines, _) in enumerate(blocks):
                    if idx > 0 and any_multi:
                        out.append("")
                    out.extend(lines)
                return out
            lines, _ = _format_command_item(res, task_filter, max_lines)
            if status == "failed" and res.get("msg"):
                lines.append(f"[FAIL] {res['msg']}")
            return lines

        if action in SYSTEMD_ACTIONS:
            if "results" in res and isinstance(res["results"], list):
                return [_format_systemd_item(e) for e in res["results"] if not e.get("skipped")]
            return [_format_systemd_item(res)]

        if action in STAT_ACTIONS:
            if "results" in res and isinstance(res["results"], list):
                return [_format_stat_item(e) for e in res["results"] if not e.get("skipped")]
            return [_format_stat_item(res)]

        if action in SLURP_ACTIONS:
            return _format_slurp(res, max_lines)

        if action in URI_ACTIONS:
            return _format_uri(res, max_lines)

        if _is_censored(res):
            return []
        if status == "failed":
            return [f"[FAIL] {res.get('msg', 'task failed')}"]
        return [f"[{action}] ok"]

    def v2_playbook_on_start(self, playbook: Any) -> None:
        self._playbook_name = os.path.basename(getattr(playbook, "_file_name", "") or "")
        self._started_at = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")

    def v2_playbook_on_play_start(self, play: Any) -> None:
        self._flush_task()
        if self._play_header_printed:
            self._emit("")
        self._current_play = play
        self._play_header_printed = False
        vm = play.get_variable_manager()
        try:
            # Resolve target host names when available (respects --limit)
            inv = getattr(vm, "_inventory", None)
            if inv is not None:
                self._play_hosts = sorted(h.get_name() for h in inv.get_hosts(play.hosts))
            else:
                self._play_hosts = []
        except Exception:
            self._play_hosts = []

    def v2_playbook_on_task_start(self, task: Any, is_conditional: bool) -> None:
        self._flush_task()
        self._current_task = task

    def _record_result(self, status: str, result: Any) -> None:
        task = result._task
        action = _short_action(task.action)
        if action in PLUMBING_ACTIONS:
            return
        res = result._result
        if action not in ASSERT_ACTIONS and _is_censored(res):
            return
        host_name = result._host.get_name()
        self._current_task = task
        self._task_buffer[host_name] = (status, res)
        if action not in ASSERT_ACTIONS:
            if status in ("failed", "unreachable"):
                self._stats_failures[host_name] = self._stats_failures.get(host_name, 0) + 1
            else:
                self._stats_checks[host_name] = self._stats_checks.get(host_name, 0) + 1

    def v2_runner_on_ok(self, result: Any) -> None:
        self._record_result("ok", result)

    def v2_runner_on_failed(self, result: Any, ignore_errors: bool = False) -> None:
        self._record_result("failed", result)

    def v2_runner_on_unreachable(self, result: Any) -> None:
        self._record_result("unreachable", result)

    def v2_runner_on_skipped(self, result: Any) -> None:
        pass

    def v2_playbook_on_stats(self, stats: Any) -> None:
        self._flush_task()
        hosts = sorted(
            set(stats.processed.keys())
            | set(self._stats_checks.keys())
            | set(self._stats_assertions.keys())
            | set(self._stats_failures.keys())
        )
        if not hosts:
            return
        self._emit("")
        self._emit(BAR)
        self._emit("SUMMARY")
        for host in hosts:
            checks = self._stats_checks.get(host, 0)
            assertions = self._stats_assertions.get(host, 0)
            failures = self._stats_failures.get(host, 0)
            s = stats.summarize(host)
            status = "PASS" if failures == 0 and s["failures"] == 0 and s["unreachable"] == 0 else "FAIL"
            self._emit(f"  {host:<16} {status}  ({checks} checks, {assertions} assertions, {failures} failed)")
        self._emit(BAR)
