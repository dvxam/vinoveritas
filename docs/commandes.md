# Référence des commandes `mise`

Toutes les opérations du dépôt (OpenTofu, Ansible, SSH, rapport Typst et documentation MkDocs) sont définies dans `mise.toml` et s'exécutent depuis n'importe quel sous-dossier du dépôt.

```bash
# Lister toutes les tâches disponibles avec leur description
mise tasks
```

!!! tip "Passer des arguments supplémentaires"
    Tout argument ajouté après le nom d'une tâche est transmis à sa dernière commande, par exemple :
    ```bash
    mise run host:ansible --check --diff
    ```

## Outils et environnement gérés par `mise.toml`

- **Outils (`[tools]`)** : `opentofu` (`1.11.1`), `uv` (`0.13.13`), `ansible-core` (`2.22.1`), `typst` (`0.15.1`), `pandoc` (`3.14`).
- **Environnement (`[env]`)** : `CLOUDSDK_CORE_PROJECT=vinoveritas-1312`, `CLOUDSDK_COMPUTE_ZONE=europe-west9-a` et `LAB_SSH_ARGS` (lu par les tâches et les inventaires Ansible).
- **SSH (`[vars] ssh_args`)** : connexion unique par IAP (`debian`, `StrictHostKeyChecking=accept-new`), sans rien configurer dans `~/.ssh/config`.

## Étape 1 — Hôte GCP (`host:*`)

| Tâche | Description |
|---|---|
| `mise run host:plan` | OpenTofu : affiche les changements prévus sur GCP |
| `mise run host:apply` | OpenTofu : crée ou met à jour la VM hôte (`lab-vm-host`) |
| `mise run host:ansible` | Ansible : configure l'hôte (libvirt, images Debian et Ubuntu de base, Cockpit) |
| `mise run host:verify` | Contrôles en lecture seule sur la VM hôte |
| `mise run host:proof` | Contrôles + enregistrement dans `report/preuves/host-verify.txt` |
| `mise run host:up` | Enchaîne `host:apply`, `host:ansible` puis `host:proof` |
| `mise run host:forget-key` | Supprime la clé d'hôte SSH connue de `lab-vm-host` après recréation |

## Étape 2 — Réseaux et OVS (`network:*`)

| Tâche | Description |
|---|---|
| `mise run network:plan` | OpenTofu : affiche les changements prévus dans libvirt |
| `mise run network:apply` | OpenTofu : crée ou met à jour les réseaux, le pool `lab` et la VM OVS |
| `mise run network:ansible` | Ansible : configure Open vSwitch dans la VM OVS |
| `mise run network:verify` | Contrôles en lecture seule des réseaux libvirt et d'Open vSwitch |
| `mise run network:proof` | Contrôles + enregistrement dans `report/preuves/network-verify.txt` |
| `mise run network:up` | Enchaîne `network:apply`, `network:ansible` puis `network:proof` |
| `mise run network:ssh` | Ouvre une session SSH sur la VM OVS (rebond par l'hôte) |
| `mise run network:forget-key` | Supprime la clé d'hôte SSH connue de `192.168.206.2` après recréation |

## Étape 3 — Pare-feu FW01 (`firewall:*`)

| Tâche | Description |
|---|---|
| `mise run firewall:plan` | OpenTofu : affiche les changements prévus dans libvirt |
| `mise run firewall:apply` | OpenTofu : crée ou met à jour la VM `fw01` (Debian, nftables) |
| `mise run firewall:ansible` | Ansible : configure FW01 (VLAN, nftables, DHCP, DNS, NTP, journaux) |
| `mise run firewall:verify` | Contrôles en lecture seule de FW01 |
| `mise run firewall:proof` | Contrôles + enregistrement dans `report/preuves/firewall-verify.txt` |
| `mise run firewall:up` | Enchaîne `firewall:apply`, `firewall:ansible` puis `firewall:proof` |
| `mise run firewall:open-f21` | Active la règle temporaire F21 (SSH d'ADMIN vers POSTES) sur FW01 |
| `mise run firewall:close` | Retire toutes les règles temporaires de FW01 |
| `mise run firewall:rebuild-proof` | Détruit puis reconstruit FW01 depuis l'IaC, rattache l'agent Zabbix, vérifie et enregistre le RTO dans `report/preuves/firewall-rebuild.txt` |
| `mise run firewall:ssh` | Ouvre une session SSH sur FW01 (`debian`) (rebond hôte + OVS) |
| `mise run firewall:forget-key` | Supprime la clé d'hôte SSH connue de `10.50.10.1` après recréation |

## Étape 4 — ADMIN01 (`admin:*`)

| Tâche | Description |
|---|---|
| `mise run admin:plan` | OpenTofu : affiche les changements prévus dans libvirt |
| `mise run admin:apply` | OpenTofu : crée ou met à jour la VM `admin01` |
| `mise run admin:ansible` | Ansible : configure ADMIN01 (APT en HTTPS, outils d'administration, durcissement SSH) |
| `mise run admin:verify` | Contrôles en lecture seule d'ADMIN01 |
| `mise run admin:proof` | Contrôles + enregistrement dans `report/preuves/admin-verify.txt` |
| `mise run admin:up` | Enchaîne `admin:apply`, `admin:ansible` puis `admin:proof` |
| `mise run admin:ssh` | Ouvre une session SSH sur ADMIN01 (rebond hôte + OVS) |
| `mise run admin:forget-key` | Supprime la clé d'hôte SSH connue de `10.50.10.10` après recréation |

## Étape 5 — DC01, Samba AD (`dc:*`)

| Tâche | Description |
|---|---|
| `mise run dc:plan` | OpenTofu : affiche les changements prévus dans libvirt |
| `mise run dc:apply` | OpenTofu : crée ou met à jour la VM `dc01` (Debian, Samba AD) |
| `mise run dc:ansible` | Ansible : configure DC01 (Samba AD DC, DNS, NTP, OU, comptes, groupes) |
| `mise run dc:verify` | Contrôles en lecture seule de DC01 |
| `mise run dc:proof` | Contrôles + enregistrement dans `report/preuves/dc-verify.txt` |
| `mise run dc:up` | Enchaîne `dc:apply`, `dc:ansible` puis `dc:proof` |
| `mise run dc:ssh` | Ouvre une session SSH sur DC01 (rebond hôte + OVS) |
| `mise run dc:forget-key` | Supprime la clé d'hôte SSH connue de `10.50.20.10` après recréation |

## Étape 6 — FS01, Samba (`files:*`)

| Tâche | Description |
|---|---|
| `mise run files:plan` | OpenTofu : affiche les changements prévus dans libvirt |
| `mise run files:apply` | OpenTofu : crée ou met à jour la VM `fs01` (Debian, Samba) |
| `mise run files:ansible` | Ansible : configure FS01 (membre du domaine, partages, ACL, chiffrement SMB, audit) |
| `mise run files:verify` | Contrôles en lecture seule de FS01 |
| `mise run files:proof` | Contrôles + enregistrement dans `report/preuves/files-verify.txt` |
| `mise run files:up` | Enchaîne `files:apply`, `files:ansible` puis `files:proof` |
| `mise run files:ssh` | Ouvre une session SSH sur FS01 (rebond hôte + OVS) |
| `mise run files:web` | Ouvre le tunnel vers Cockpit sur FS01 : fichiers et droits (`https://localhost:9092`, `Ctrl-C` pour fermer) |
| `mise run files:forget-key` | Supprime la clé d'hôte SSH connue de `10.50.20.20` après recréation |

## Étape 7 — CLIENT01, Ubuntu Desktop (`client:*`)

| Tâche | Description |
|---|---|
| `mise run client:plan` | OpenTofu : affiche les changements prévus dans libvirt |
| `mise run client:apply` | OpenTofu : crée ou met à jour la VM `client01` (Ubuntu Desktop) |
| `mise run client:ansible` | Ansible : configure CLIENT01 (bureau, jonction au domaine, administrateurs locaux, mises à jour), F21 ouverte |
| `mise run client:verify` | Contrôles en lecture seule de CLIENT01 (F21 ouverte) |
| `mise run client:proof` | Contrôles + enregistrement dans `report/preuves/client-verify.txt` |
| `mise run client:up` | Ouvre F21, enchaîne `client:apply`, `client:ansible` et `client:proof`, puis referme F21 même en cas d'échec |
| `mise run client:ssh` | Ouvre une session SSH sur CLIENT01 (`ubuntu`, F21 ouverte) (rebond hôte + OVS) |
| `mise run client:forget-key` | Supprime la clé d'hôte SSH connue de `10.50.30.100` après recréation |

## Étape 8 — SUPERVISION01, Zabbix (`supervision:*`)

| Tâche | Description |
|---|---|
| `mise run supervision:plan` | OpenTofu : affiche les changements prévus dans libvirt |
| `mise run supervision:apply` | OpenTofu : crée ou met à jour la VM `supervision01` (Debian, Zabbix) |
| `mise run supervision:ansible` | Ansible : configure le serveur Zabbix et les agents, sauf CLIENT01 |
| `mise run supervision:client` | Ouvre F21, installe l'agent de CLIENT01, puis referme F21 même en cas d'échec |
| `mise run supervision:verify` | Contrôles en lecture seule du serveur et des agents, sauf CLIENT01 |
| `mise run supervision:proof` | Contrôles + enregistrement dans `report/preuves/supervision-verify.txt` |
| `mise run supervision:up` | Enchaîne `supervision:apply`, `supervision:ansible` puis `supervision:proof` |
| `mise run supervision:web` | Ouvre le tunnel vers la console Zabbix (`https://localhost:8443`, `Ctrl-C` pour fermer) |
| `mise run supervision:ssh` | Ouvre une session SSH sur SUPERVISION01 (rebond hôte + OVS) |
| `mise run supervision:forget-key` | Supprime la clé d'hôte SSH connue de `10.50.20.40` après recréation |

## Étape 9 — SIEM01, Wazuh (`siem:*`)

| Tâche | Description |
|---|---|
| `mise run siem:plan` | OpenTofu : affiche les changements prévus dans libvirt |
| `mise run siem:apply` | OpenTofu : crée ou met à jour la VM `siem01` (Debian, Wazuh) |
| `mise run siem:ansible` | Ansible : configure le serveur Wazuh et les agents, sauf CLIENT01 |
| `mise run siem:client` | Ouvre F21, installe l'agent Wazuh de CLIENT01, puis referme F21 même en cas d'échec |
| `mise run siem:verify` | Contrôles en lecture seule du serveur Wazuh, des règles (`wazuh-logtest`) et des agents, sauf CLIENT01 |
| `mise run siem:proof` | Contrôles + enregistrement dans `report/preuves/siem-verify.txt` |
| `mise run siem:up` | Enchaîne `siem:apply`, `siem:ansible` puis `siem:proof` |
| `mise run siem:web` | Ouvre le tunnel vers la console Wazuh (`https://localhost:8444`, `Ctrl-C` pour fermer) |
| `mise run siem:ssh` | Ouvre une session SSH sur SIEM01 (rebond hôte + OVS) |
| `mise run siem:forget-key` | Supprime la clé d'hôte SSH connue de `10.50.20.30` après recréation |

## Orchestration et exploitation du labo

| Tâche | Description |
|---|---|
| `mise run lab:up` | Lance toutes les étapes dans l'ordre (`host:up`, `network:up`, `firewall:up`, `admin:up`, `dc:up`, `files:up`, `client:up`, `supervision:up`, `supervision:client`, `siem:up`, `siem:client`), en s'arrêtant à la première erreur |
| `mise run lab:proof` | Régénère les preuves des étapes 1 à 6, 8 et 9 (`host:proof`, `network:proof`, `firewall:proof`, `admin:proof`, `dc:proof`, `files:proof`, `supervision:proof`, `siem:proof`) ; celle de CLIENT01 demande F21 ouverte (`client:up`) |
| `mise run lab:test` | Exécute la recette transverse inter-machines (`infra/tests/recette.yml`) en trois phases (`pre-f21`, `F21` ouverte puis refermée) |
| `mise run lab:test-proof` | Exécute la recette transverse et enregistre la preuve dans `report/preuves/recette-verify.txt` |
| `mise run lab:idempotence-proof` | Vérifie l'absence de dérive OpenTofu (`2-network`, `3-firewall`) et `changed=0` sur `network.yml`, `firewall.yml`, `dc.yml` et `files.yml` (`report/preuves/idempotence-verify.txt`) |
| `mise run ssh` | Session SSH sur `lab-vm-host` (avec un argument : exécute la commande à distance) |
| `mise run cockpit` | Ouvre le tunnel SSH vers Cockpit (`https://localhost:9090`, `Ctrl-C` pour fermer) |
| `mise run passwords` | Affiche en clair les comptes et leurs mots de passe : domaine, Zabbix, Wazuh, Cockpit (lecture locale, sans connexion au labo) |
| `mise run start` | Démarre la VM hôte GCP (`lab-vm-host`) |
| `mise run stop` | Arrête la VM hôte GCP (le disque reste facturé) |

## Rapport Typst (`report:*`)

| Tâche | Description |
|---|---|
| `mise run report:index` | Liste `report/captures/` et `report/preuves/` dans `report/build/fichiers.json` |
| `mise run report:pdf` | Compile `report/build/rapport.pdf` |
| `mise run report:watch` | Recompile `report/build/rapport.pdf` à chaque modification |
| `mise run report:check` | Contrôle strict : échoue si une mesure n'a aucun test réussi |
| `mise run report:html` | Compile `report/build/rapport.html` (export HTML expérimental de Typst) |
| `mise run report:md` | Exporte `report/build/rapport.md` (via `report:html` puis Pandoc) |

## Documentation MkDocs (`docs:*`)

| Tâche | Description |
|---|---|
| `mise run docs:report` | Génère les pages web du rapport (`docs/rapport/`, schémas SVG et captures) depuis Typst |
| `mise run docs:serve` | Génère le rapport web puis lance un serveur local MkDocs Material avec rechargement automatique (`uvx`) |
| `mise run docs:build` | Génère le rapport web puis construit le site statique dans `site/` en mode strict (`mkdocs build --strict`) |
