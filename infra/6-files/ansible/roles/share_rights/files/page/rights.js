"use strict";

/* global cockpit */

const LABELS = { rw: "Écriture", ro: "Lecture", none: "–" };

const byId = id => document.getElementById(id);

function element(tag, { text, className, title } = {}, ...children) {
    const node = document.createElement(tag);
    if (text !== undefined) node.textContent = text;
    if (className) node.className = className;
    if (title) node.title = title;
    node.append(...children);
    return node;
}

const badge = (level, title) => element("span", { text: LABELS[level], className: `level ${level}`, title });

function showMatrix({ users, shares }) {
    const head = element("tr", {}, element("th", { text: "Utilisateur" }));
    for (const share of shares) {
        const cell = element("th", { text: share.name, title: share.comment });
        if (share.audited) cell.append(element("span", { text: "audité", className: "audited" }));
        head.append(cell);
    }

    const rows = users.map(user => {
        const name = element("th", { text: user.name });
        name.append(element("span", { text: user.login + (user.disabled ? " (désactivé)" : ""), className: "login" }));
        const row = element("tr", {}, name);
        for (const share of shares) {
            const right = share.rights[user.login];
            row.append(element("td", {}, right ? badge(right.level, `Par ${right.via.join(", ")}`) : badge("none")));
        }
        row.dataset.search = `${user.name} ${user.login}`.toLowerCase();
        return row;
    });

    byId("matrix").tHead.replaceChildren(head);
    byId("matrix").tBodies[0].replaceChildren(...rows);
    byId("matrix").hidden = false;
}

function showGroups({ shares }) {
    byId("groups").replaceChildren(...shares.map(share => element("div", { className: "card" },
        element("h3", { text: share.name }),
        element("p", { text: share.path }),
        ...Object.entries(share.acl).map(([group, level]) =>
            element("div", {}, element("span", { text: group }), badge(level))))));
    byId("details").hidden = false;
}

function applyFilter() {
    const wanted = byId("filter").value.trim().toLowerCase();
    for (const row of byId("matrix").tBodies[0].rows)
        row.hidden = !row.dataset.search.includes(wanted);
}

async function load() {
    const status = byId("status");
    byId("refresh").disabled = true;
    status.className = "";
    status.textContent = "Lecture des droits…";
    try {
        const output = await cockpit.spawn(["/usr/local/sbin/share-rights"], { superuser: "require", err: "message" });
        const data = JSON.parse(output);
        showMatrix(data);
        showGroups(data);
        applyFilter();
        status.textContent = `Lu sur FS01 à ${new Date().toLocaleTimeString("fr-FR")}. Survoler un droit pour voir le groupe qui le donne.`;
    } catch (error) {
        byId("matrix").hidden = true;
        byId("details").hidden = true;
        status.className = "error";
        status.textContent = error.problem === "access-denied"
            ? "Activer l'accès administrateur en haut de Cockpit, puis actualiser."
            : `Lecture impossible : ${error.message || error}`;
    } finally {
        byId("refresh").disabled = false;
    }
}

// Follow the theme chosen in Cockpit, stored by its shell
function applyTheme() {
    const style = localStorage.getItem("shell:style") || "auto";
    document.documentElement.style.colorScheme = style === "auto" ? "light dark" : style;
}

window.addEventListener("storage", applyTheme);
applyTheme();

byId("refresh").addEventListener("click", load);
byId("filter").addEventListener("input", applyFilter);
load();
