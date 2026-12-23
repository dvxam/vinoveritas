# Référence des commandes `mise`

Toutes les commandes du projet (infrastructure, accès SSH, tunnels web, recette, rapport Typst et documentation) sont regroupées dans `mise.toml` et s'exécutent depuis n'importe quel dossier du dépôt.

```bash
# Afficher la liste interactive des 46 tâches avec leur description
mise tasks
```

---

## Les commandes du quotidien

| Besoin | Commande |
|---|---|
| Installer tous les outils du projet | `mise install` |
| Démarrer / arrêter la VM hôte GCP | `mise run start` / `mise run stop` |
| Déployer tout le labo dans l'ordre (étapes 1 à 11) | `mise run lab:up` |
| Déployer une seule étape (ex. pare-feu) | `mise run up firewall` |
| Se connecter en SSH à une machine (ex. DC01) | `mise run ssh dc01` |
| Ouvrir les consoles web (Cockpit / FS01 / Zabbix / Wazuh / Backrest) | `mise run cockpit` · `mise run files:web` · `mise run supervision:web` · `mise run siem:web` · `mise run backup:web` |
| Lancer les tests de recette transverses | `mise run lab:test` *(ou `lab:test-proof` pour la preuve)* |
| Afficher tous les comptes et mots de passe | `mise run passwords` |
| Compiler le rapport PDF / prévisualiser le site | `mise run report:pdf` / `mise run docs:serve` |

---

## Cycle d'une étape (`<step>`)

Huit tâches génériques pilotent n'importe quelle étape via le script `infra/bin/lab`. Les arguments supplémentaires sont transmis directement à OpenTofu ou Ansible (par exemple `mise run ansible dc --check --diff`).

| Tâche | Ce qu'elle fait |
|---|---|
| `mise run plan <step>` | OpenTofu : affiche les changements prévus sans rien modifier |
| `mise run apply <step>` | OpenTofu : crée ou met à jour les ressources de l'étape |
| `mise run ansible <step> [args...]` | Ansible : configure la machine (`supervision` et `siem` excluent automatiquement `client01`) |
| `mise run verify <step> [args...]` | Ansible : exécute les contrôles en lecture seule (`--tags verify`) |
| `mise run proof <step>` | Ansible : lance les contrôles et enregistre `report/preuves/<step>-verify.txt` |
| `mise run up <step>` | Enchaîne `apply`, `ansible` et `proof` (ouvre puis referme automatiquement F21 pour `client`, F22 pour `backup`) |
| `mise run ssh [host\|step] [cmd...]` | Ouvre un shell SSH (ou exécute une commande) ; sans argument, ouvre `lab-vm-host` |
| `mise run forget-key <host\|step>` | Supprime la clé SSH mémorisée après recréation d'une machine |

### Étapes et alias de machines reconnus

| Étape (`<step>`) | Alias machine (`<host>`) | Cible |
|---|---|---|
| `host` | `lab-vm-host` | VM hôte GCP (`10.10.0.x`) |
| `network` | `ovs` | Commutateur Open vSwitch (`192.168.206.2` / `10.50.10.2`) |
| `firewall` | `fw01` | Pare-feu FW01 (`10.50.10.1`) |
| `admin` | `admin01` | Poste d'administration (`10.50.10.10`) |
| `dc` | `dc01` | Contrôleur de domaine Samba AD (`10.50.20.10`) |
| `files` | `fs01` | Serveur de fichiers Samba (`10.50.20.20`) |
| `client` | `client01` | Poste Ubuntu Desktop (`10.50.30.100`, F21 requise) |
| `supervision` | `supervision01` | Serveur Zabbix (`10.50.20.40`) |
| `siem` | `siem01` | Serveur SIEM Wazuh (`10.50.20.30`) |
| `backup` | `backup01` | Serveur de sauvegarde restic (`10.50.40.10`, F22 requise) |
| `nextcloud` | `nextcloud01`, `portail01` | Nextcloud (`10.50.60.20`) et son portail (`10.50.60.10`) |
| `ia` | `ia01` | Assistant local (`10.50.20.50`) |

Exemples courants :

```bash
mise run ssh host sudo passwd debian   # Définir le mot de passe Cockpit de l'hôte
mise run ssh fs01 sudo passwd debian   # Définir le mot de passe Cockpit de FS01
mise run ansible firewall --check      # Simuler un passage Ansible sur FW01
mise run proof dc                      # Régénérer report/preuves/dc-verify.txt
```

---

## Opérations spécifiques et tunnels web

| Tâche | Description |
|---|---|
| `mise run firewall:open-f21` | Active la règle temporaire F21 (SSH d'ADMIN vers POSTES) sur FW01 |
| `mise run firewall:open-f22` | Active la règle temporaire F22 (SSH d'ADMIN01 vers BACKUP01) sur FW01 |
| `mise run firewall:close` | Retire toutes les règles temporaires de FW01 |
| `mise run firewall:rebuild-proof` | Détruit puis reconstruit FW01 depuis l'IaC, rattache Zabbix, vérifie et enregistre le RTO (`report/preuves/firewall-rebuild.txt`) |
| `mise run files:samples` | Génère des documents fictifs pour chaque service et les ajoute aux partages de `FS01`, sans écraser l'existant |
| `mise run dc:backup-proof` | Sauvegarde l'annuaire, le restaure à part sur DC01 et enregistre la preuve (`report/preuves/dc-backup-verify.txt`) |
| `mise run supervision:client` | Ouvre F21, installe l'agent Zabbix sur `CLIENT01`, puis referme F21 même en cas d'échec |
| `mise run siem:client` | Ouvre F21, installe l'agent Wazuh sur `CLIENT01`, puis referme F21 même en cas d'échec |
| `mise run backup:restore-proof` | Ouvre F22, perd un fichier sur FS01, le restaure depuis BACKUP01 et enregistre la preuve (`report/preuves/backup-restore-verify.txt`), puis referme F22 |
| `mise run cockpit` | Tunnel vers Cockpit sur l'hôte : `https://localhost:9090` (`Ctrl-C` pour fermer) |
| `mise run files:web` | Tunnel vers Cockpit sur FS01 (fichiers et droits) : `https://localhost:9092` |
| `mise run supervision:web` | Tunnel vers la console Zabbix (via OVS, flux F29) : `https://localhost:8443` |
| `mise run siem:web` | Tunnel vers la console Wazuh (via OVS, flux F25) : `https://localhost:8444` |
| `mise run backup:web` | Tunnel vers la console Backrest (via ADMIN01, F22 ouverte le temps de la connexion) : `http://localhost:9898` |
| `mise run nextcloud:web` | Tunnel vers Nextcloud, du côté extérieur de FW01 (flux F30) : `https://localhost:8445` |
| `mise run nextcloud:agents` | Installe les agents Zabbix et Wazuh sur `PORTAIL01` et `NEXTCLOUD01` |
| `mise run nextcloud:test-proof` | Parcourt Nextcloud comme un visiteur depuis le WAN de FW01 et enregistre la preuve (`report/preuves/nextcloud-visitor-verify.txt`) |
| `mise run nextcloud:android` | Donne le tunnel `nextcloud:web` à l'émulateur Android ou à un téléphone en USB |
| `mise run ia:web` | Tunnel vers l'assistant : `https://localhost:8446` |
| `mise run ia:agents` | Installe les agents Zabbix et Wazuh sur `IA01` |
| `mise run ia:test-proof` | Pose les questions de test à l'assistant et enregistre la preuve (`report/preuves/ia-questions-verify.txt`) |

---

## Orchestration, recette et cycle de vie du labo

| Tâche | Description |
|---|---|
| `mise run lab:up` | Lance les 12 étapes dans l'ordre (`up host` … `up ia`, plus `supervision:client`, `siem:client`, `nextcloud:agents` et `ia:agents`), en s'arrêtant à la première erreur |
| `mise run lab:proof` | Régénère les preuves des étapes 1 à 6, 8, 9, 11 et 12 *(celles de `CLIENT01` et `BACKUP01` demandent F21 ou F22 : `mise run up client`, `mise run up backup`)* |
| `mise run lab:test` | Exécute la recette transverse inter-machines (`infra/tests/recette.yml`) en trois phases (`pre-f21`, `F21` ouverte puis refermée) |
| `mise run lab:test-proof` | Exécute la recette transverse et enregistre la preuve dans `report/preuves/recette-verify.txt` |
| `mise run lab:idempotence-proof` | Vérifie l'absence de dérive OpenTofu (`2-network`, `3-firewall`) et `changed=0` sur `network`, `firewall`, `dc` et `files` (`report/preuves/idempotence-verify.txt`) |
| `mise run passwords` | Liste en clair les comptes et mots de passe (domaine, Zabbix, Wazuh, sauvegardes, Cockpit), en lecture locale |
| `mise run start` | Démarre la VM hôte GCP (`lab-vm-host`) |
| `mise run stop` | Arrête la VM hôte GCP *(le disque reste facturé)* |

---

## Rapport Typst et documentation MkDocs

| Tâche | Description |
|---|---|
| `mise run report:index` | Liste `report/captures/` et `report/preuves/` dans `report/build/fichiers.json` |
| `mise run report:pdf` | Compile `report/build/rapport.pdf` |
| `mise run report:watch` | Recompile `report/build/rapport.pdf` à chaque modification |
| `mise run report:check` | Contrôle strict : échoue si une mesure n'a aucun test réussi |
| `mise run report:html` | Compile `report/build/rapport.html` (export HTML expérimental de Typst) |
| `mise run report:md` | Exporte `report/build/rapport.md` (via `report:html` puis Pandoc) |
| `mise run docs:report` | Exporte les chapitres web du rapport (`docs/rapport/`, schémas SVG et captures) depuis Typst |
| `mise run docs:serve` | Génère le rapport web puis lance un serveur local MkDocs Material avec rechargement automatique |
| `mise run docs:build` | Génère le rapport web puis construit le site statique dans `site/` en mode strict (`--strict`) |

---

## Sous le capot — Outils et configuration

??? info "Outils, variables d'environnement et chaîne SSH"
    - **Outils gérés par `[tools]` dans `mise.toml`** : `opentofu` (`1.11.1`), `uv` (`0.13.13`), `ansible-core` (`2.22.1`), `typst` (`0.15.1`), `pandoc` (`3.14`).
    - **Environnement (`[env]`)** : `CLOUDSDK_CORE_PROJECT=vinoveritas-1312` et `CLOUDSDK_COMPUTE_ZONE=europe-west9-a` (lus automatiquement par `gcloud`, sans avoir à passer `--project` ni `--zone`).
    - **SSH centralisé (`infra/ssh_config`)** : toute la chaîne `Mac → IAP → lab-vm-host → ovs → VM 10.50.*` est déclarée dans `infra/ssh_config` et utilisée par `infra/bin/lab-ssh`, `infra/bin/lab` et `infra/ansible/inventory.yml`. Aucune configuration manuelle n'est requise dans `~/.ssh/config`.
