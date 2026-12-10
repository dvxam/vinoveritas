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
| `mise run host:ansible` | Ansible : configure l'hôte (libvirt, image Debian de base, Cockpit) |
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

## Étape 3 — pfSense (`pfsense:*`)

| Tâche | Description |
|---|---|
| `mise run pfsense:media` | Ansible : télécharge l'ISO pfSense et construit l'ISO `BOOTSTRAP` sur l'hôte |
| `mise run pfsense:plan` | OpenTofu : affiche les changements prévus dans libvirt |
| `mise run pfsense:apply` | OpenTofu : crée ou met à jour la VM `pfsense` |
| `mise run pfsense:ansible` | Ansible : installe `pfsensible.core`, attend SSH puis configure pfSense |
| `mise run pfsense:verify` | Contrôles en lecture seule des médias et de la configuration pfSense |
| `mise run pfsense:proof` | Contrôles + enregistrement dans `report/preuves/pfsense-verify.txt` |
| `mise run pfsense:up` | Enchaîne `pfsense:media`, `pfsense:apply`, `pfsense:ansible` puis `pfsense:proof` |
| `mise run pfsense:ssh` | Ouvre une session SSH sur pfSense (`admin`, menu console, rebond hôte + OVS) |
| `mise run pfsense:forget-key` | Supprime la clé d'hôte SSH connue de `10.50.10.1` après recréation |

## Orchestration et exploitation du labo

| Tâche | Description |
|---|---|
| `mise run lab:up` | Lance toutes les étapes dans l'ordre (`host:up`, `network:up`, `pfsense:up`) |
| `mise run lab:proof` | Régénère les preuves de toutes les étapes (`host:proof`, `network:proof`, `pfsense:proof`) |
| `mise run ssh` | Session SSH sur `lab-vm-host` (avec un argument : exécute la commande à distance) |
| `mise run cockpit` | Ouvre le tunnel SSH vers Cockpit (`https://localhost:9090`, `Ctrl-C` pour fermer) |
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
