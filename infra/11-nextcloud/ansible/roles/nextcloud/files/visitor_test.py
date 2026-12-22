#!/usr/bin/env python3
"""Walk through the portal like a visitor: password, QR code, six-digit code, files.

Usage: visitor_test.py URL ADDRESS FILE. The name in URL is reached at ADDRESS. Reads JSON on
stdin: login, password (allowed account), other_login, other_password (another department). FILE is a file of FacturesClients.
The allowed account must not have registered a phone yet.
"""
import base64
import hashlib
import hmac
import http.cookiejar
import json
import re
import socket
import ssl
import struct
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

BASE, ADDRESS, SAMPLE = sys.argv[1].rstrip("/"), sys.argv[2], sys.argv[3]
ACCOUNTS = json.load(sys.stdin)
failures = 0

# Someone outside has no access to the DNS of the domain
connect = socket.create_connection
socket.create_connection = lambda target, *args, **kwargs: connect((ADDRESS, target[1]), *args, **kwargs)


def check(name, ok, detail=""):
    global failures
    failures += not ok
    print(f"[{'OK' if ok else 'FAIL'}] {name}" + (f" ({detail})" if detail else ""), flush=True)


def totp(secret, shift=0):
    key = base64.b32decode(secret + "=" * (-len(secret) % 8))
    digest = hmac.new(key, struct.pack(">Q", int(time.time()) // 30 + shift), hashlib.sha1).digest()
    start = digest[-1] & 15
    return f"{(struct.unpack('>I', digest[start:start + 4])[0] & 0x7FFFFFFF) % 10**6:06d}"


class Redirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, *args):
        followed = super().redirect_request(request, *args)
        self.last = followed
        return followed


class Visitor:
    def __init__(self):
        # The certificate of the lab is self-signed
        context = ssl._create_unverified_context()
        self.redirect = Redirect()
        self.opener = urllib.request.build_opener(
            self.redirect,
            urllib.request.HTTPSHandler(context=context),
            urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
        self.token = ""

    def call(self, method, path, data=None, headers=None):
        url = path if path.startswith("http") else BASE + path
        request = urllib.request.Request(url, data=data, method=method, headers={
            "requesttoken": self.token, "Origin": BASE, "User-Agent": "visitor-test", **(headers or {})})
        self.redirect.last = None
        try:
            with self.opener.open(request, timeout=60) as reply:
                status, body, url = reply.status, reply.read(), reply.geturl()
        except urllib.error.HTTPError as error:
            if error.code == 429:
                # The portal slows logins down: wait, and only repeat what it has refused
                time.sleep(7)
                if self.redirect.last:
                    return self.call("GET", self.redirect.last.full_url)
                return self.call(method, path, data, headers)
            status, body, url = error.code, error.read(), error.geturl()
        found = re.search(rb'data-requesttoken="([^"]+)"', body)
        if found:
            self.token = found.group(1).decode()
        return status, body, url

    def form(self, path, **fields):
        return self.call("POST", path, urllib.parse.urlencode({**fields, "requesttoken": self.token}).encode())

    def login(self, login, password):
        self.call("GET", "/index.php/login")
        return self.form("/index.php/login", user=login, password=password, timezone="Europe/Paris", timezone_offset="1")[2]

    def list(self, login, folder=""):
        status, body, _ = self.call("PROPFIND", f"/remote.php/dav/files/{login}/{folder}", headers={"Depth": "1"})
        names = [urllib.parse.unquote(h).rstrip("/").split("/")[-1] for h in re.findall(r"<d:href>([^<]+)", body.decode())]
        return status, names[1:]


login, password = ACCOUNTS["login"], ACCOUNTS["password"]

url = Visitor().login(ACCOUNTS["other_login"], ACCOUNTS["other_password"])
check(f"Account of another department refused: {ACCOUNTS['other_login']}", "/login?" in url, url)

url = Visitor().login(login, "wrong-" + password)
check(f"Wrong password refused: {login}", "/login?" in url, url)

visitor = Visitor()
url = visitor.login(login, password)
check("First logon: the phone must be registered", "/login/setupchallenge" in url, url)
status, _ = visitor.list(login)
check("No file before the code is entered", status in (401, 403), f"HTTP {status}")

visitor.call("GET", "/index.php/login/setupchallenge/totp")
post = lambda **data: visitor.call("POST", "/index.php/apps/twofactor_totp/settings/enable", json.dumps(data).encode(),
                                   {"Content-Type": "application/json", "Accept": "application/json"})
status, body, _ = post(state=1)
created = json.loads(body) if status == 200 else {}
secret = created.get("secret", "")
check("QR code offered", created.get("qrUrl", "").startswith("otpauth://totp/"), f"HTTP {status}")
if not secret:
    sys.exit(1)
status, body, _ = post(state=2, code=totp(secret))
check("Phone registered with its first code", status == 200 and json.loads(body)["state"] == 2, f"HTTP {status}")

basic = base64.b64encode(f"{login}:{password}".encode()).decode()
status, _, _ = Visitor().call("PROPFIND", f"/remote.php/dav/files/{login}/", headers={"Depth": "1", "Authorization": f"Basic {basic}"})
check("Password alone refused outside the web page", status == 401, f"HTTP {status}")

visitor = Visitor()
url = visitor.login(login, password)
check("Next logon: the code is asked for", "/login/selectchallenge" in url or "/login/challenge/totp" in url, url)
visitor.call("GET", "/index.php/login/challenge/totp")
wrong = f"{(int(totp(secret)) + 500000) % 10**6:06d}"
visitor.form("/index.php/login/challenge/totp", challenge=wrong)
status, _ = visitor.list(login)
check("Wrong code refused", status in (401, 403), f"HTTP {status}")

# A code only works once: the next one, accepted by the clock tolerance
visitor.call("GET", "/index.php/login/challenge/totp")
visitor.form("/index.php/login/challenge/totp", challenge=totp(secret, 1))
status, names = visitor.list(login)
check("Right code accepted, shares listed", status == 207 and "FacturesClients" in names, ", ".join(sorted(names)))
check("Shares of the other departments absent", not {"RH", "Comptabilite", "Direction", "Informatique"} & set(names))

folder = f"/remote.php/dav/files/{login}/FacturesClients/"
# Nextcloud only knows a file once its folder has been opened, as in the browser
for share in ("FacturesClients", "Commercial"):
    status, names = visitor.list(login, share)
    check(f"Share opened: {share}", status == 207, f"HTTP {status}, {len(names)} entries")
status, body, _ = visitor.call("GET", folder + urllib.parse.quote(SAMPLE))
check(f"Invoice opened: {SAMPLE}", status == 200 and body.startswith(b"%PDF"), f"HTTP {status}, {len(body)} bytes")
for share in ("FacturesClients", "Commercial"):
    status, _, _ = visitor.call("PUT", f"/remote.php/dav/files/{login}/{share}/visitor-test.txt", b"test")
    check(f"Writing refused in {share}", status == 403, f"HTTP {status}")
status, _, _ = visitor.call("PUT", f"/remote.php/dav/files/{login}/visitor-test.txt", b"test")
check("Nothing stored on Nextcloud itself", status in (403, 507), f"HTTP {status}")
status, _, _ = visitor.call("DELETE", folder + urllib.parse.quote(SAMPLE))
check("Deleting refused", status == 403, f"HTTP {status}")

sys.exit(1 if failures else 0)
