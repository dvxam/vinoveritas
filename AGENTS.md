# Instructions pour les agents — vinoveritas

Dépôt unique du TP « Sécurisation d'une infrastructure Windows » (IRIS, module Administration serveur Windows), rédigé seul, en français : le rapport (`report/`) et le labo qui le met en œuvre (`infra/`). Il reprend, **étape par étape**, les anciens dépôts `vinoveritas-book` (rapport : brouillons, LaTeX, Typst) et `vinoveritas-lab` (labo sur serveur OVH), qui ne sont plus la source.

## Organisation

| Emplacement | Contenu |
|---|---|
| `report/` | Rapport en Typst, document de référence |
| `report/rapport_tp_windows.typ` | Mise en page, page de titre, inclusion des sections |
| `report/charte.typ`, `report/macros.typ` | Charte graphique (polices, couleurs, tableaux, schémas) et fonctions partagées |
| `report/sections/*.typ` | Une section par fichier : `contexte`, `mission1` à `mission8`, `synthese`, `annexes` |
| `report/data/*.yaml` | Risques, mesures et tests (`risques.yaml`, `mesures.yaml`, `tests.yaml`) |
| `report/tracabilite.typ` | Tableaux tirés des données, contrôles de cohérence |
| `report/captures/`, `report/preuves/` | Captures d'écran et sorties des contrôles du labo |
| `report/fonts/` | Source Sans 3 et Source Code Pro, passées à Typst par `--font-path fonts` |
| `docs/` | Sources Markdown du site MkDocs Material (accueil vulgarisé, architecture, guide du labo, commandes) |
| `infra/1-host/` | Étape 1 : VM hôte du labo sur GCP (`tofu/`, `ansible/`) |
| `infra/2-network/` | Étape 2 : réseaux libvirt (`nat`, segments isolés) et VM Open vSwitch (`tofu/`, `ansible/`) |
| `infra/3-firewall/` | Étape 3 : FW01, pare-feu et routeur Debian 13 (`tofu/` : VM, réseau et VLAN par cloud-init ; `ansible/` : nftables, Kea, Unbound, chrony, rsyslog) |
| `infra/4-admin/` | Étape 4 : ADMIN01, poste d'administration Debian 13 hors domaine |
| `infra/5-dc/` | Étape 5 : DC01, Samba AD DC sur Debian 13 (domaine, DNS, NTP, OU, comptes, groupes, sauvegarde) |
| `infra/6-files/` | Étape 6 : FS01, Samba membre du domaine sur Debian 13 (partages, ACL, volume LUKS2, audit) |
| `infra/6-files/samples/` | Documents fictifs des partages (fiches clients, factures, RH…) : `dataset.yaml`, `documents/*.md`, `generate.py` |
| `infra/7-client/` | Étape 7 : CLIENT01, Ubuntu Desktop joint au domaine (realmd, SSSD) |
| `infra/8-supervision/` | Étape 8 : SUPERVISION01, Zabbix 7.0 LTS sur Debian 13, et agents des autres machines |
| `infra/9-siem/` | Étape 9 : SIEM01, Wazuh 4.14 sur Debian 13, agents et règles de détection |
| `infra/10-backup/` | Étape 10 : BACKUP01, sauvegardes restic de FS01 et DC01 sur Debian 13, hors domaine, console web Backrest en lecture seule |
| `infra/11-nextcloud/` | Étape 11 : DMZ, PORTAIL01 (nginx) et NEXTCLOUD01 (Nextcloud 34) sur Debian 13, hors domaine, accès externe des commerciaux, en lecture seule |
| `infra/12-ia/` | Étape 12 : IA01, assistant local (Ollama, Open WebUI) sur Debian 13, hors domaine, une base de documents par partage, ouverte aux groupes de la matrice `shares`, sur un volume LUKS2 |
| `infra/tests/` | Tests de recette transverses (`recette.yml` : flux M3, annuaire M4, partages SMB 3 et audit M5) |
| `infra/ansible/` | Ansible partagé par les étapes : `inventory.yml`, `group_vars/all.yml` (adressage, comptes `ad_users`, matrice `shares`, chemins des secrets), `roles/` communs, `secrets/` (hors Git) |
| `infra/modules/` | Modules OpenTofu communs aux étapes (`debian_vm` : VM cloud-init, Debian ou Ubuntu, cartes nommées, VLAN) |
| `infra/ssh_config` | Chaîne SSH unique (`Mac → IAP → lab-vm-host → ovs → VM 10.50.*`, plus un rebond par `admin01` pour BACKUP01), utilisée par `lab-ssh` et Ansible |
| `infra/bin/lab` | Dispatcher des étapes (`plan`, `apply`, `ansible`, `verify`, `proof`, `up`, `ssh`, `forget-key`) |
| `infra/bin/lab-ssh` | Exécute `ssh -F infra/ssh_config`, pour OpenTofu `libvirt`, SSH interactif et les tunnels web |
| `infra/bin/lab-passwords` | Liste des comptes et de leurs mots de passe (`mise run passwords`), lue dans `group_vars/all.yml` et `secrets/` |
| `mise.toml` | Versions des outils et 46 tâches de pilotage (labo, tests, rapport, documentation) |
| `.github/workflows/` | `report.yml` (compile le rapport), `pages.yml` (site MkDocs + PDF), `pr-title.yml` (titre de PR), `release.yml` (semantic-release) |

## Règles

- **Jamais de commit au nom d'un agent** : ne jamais committer en tant que Claude, Copilot ou autre assistant. L'auteur et le committer sont l'utilisateur ; pas de ligne `Co-Authored-By`, `Claude-Session` ni aucune autre attribution à un agent dans les messages de commit et les descriptions de pull request.
- **Migration progressive** : ne reprendre des anciens dépôts que l'étape demandée. Ne pas copier en bloc ; réécrire proprement ce qui est repris.
- **Langues** : documentation (README, rapport) en français ; code, noms de ressources, variables, commentaires et messages de commit en anglais. Exception : le rapport Typst, commentaires compris, est en français.
- **Ne rien inventer** sur l'environnement réel (plage IP de l'école, réglages GCP…) : poser la question, ou laisser le point visible comme « à compléter ».
- **Rien de sensible versionné** : `*.tfvars`, état OpenTofu, secrets Ansible (`infra/ansible/secrets/` : mot de passe d'`Administrator`, clés de secours LUKS de FS01 et IA01, secrets de Zabbix et Wazuh, mot de passe de `svc-backup` clé du dépôt restic, mot de passe de Backrest, secrets de Nextcloud, secrets de l'assistant) restent hors Git (voir `.gitignore`). Exception voulue : les mots de passe initiaux des comptes du domaine se déduisent du login (`ad_initial_password_suffix`).
- **Code peu commenté** : un commentaire seulement quand le code ne dit pas le pourquoi.

## Git, versions et pull requests

- **Commits et titres de pull request en Conventional Commits**, avec une portée : `feat(report): …`, `fix(host): …`, `ci: …`, `docs: …`. `feat` donne une version mineure, `fix`/`perf` un correctif, `!` ou `BREAKING CHANGE:` une majeure ; `docs`, `ci`, `chore`, `refactor` ne changent pas la version.
- Les pull requests visent `main` et sont fusionnées par **squash** : leur titre devient le commit lu par semantic-release, et `pr-title.yml` le vérifie.
- À chaque fusion sur `main`, semantic-release calcule la version semver, crée le tag `vX.Y.Z`, met à jour `CHANGELOG.md` et publie la release avec le rapport (PDF et Markdown). **Ne jamais modifier `CHANGELOG.md` ni les tags à la main.**

## Labo

- **Google Cloud**, projet `vinoveritas-1312`, région `europe-west9` (zone `europe-west9-a`). L'ancien serveur OVH n'est plus utilisé.
- **OpenTofu** (pas Terraform), état dans le bucket GCS `vinoveritas-1312-tofu-state`, un préfixe par dossier. Committer les `.terraform.lock.hcl`.
- **Dossiers numérotés** dans l'ordre de lancement (`infra/1-host`, puis les suivants). Dans chaque étape, `tofu/` pour les ressources créées par OpenTofu et `ansible/` pour la configuration à l'intérieur des machines.
- **Un `README.md` court par étape** (`infra/<étape>/`), et dans `infra/modules/debian_vm/` et `infra/ansible/` : fiche-repère concise (15–25 lignes : rôle en 1 phrase, contenu `tofu/` et `ansible/`, commandes `mise`, lien vers la page complète de `docs/labo/`). Toute la documentation détaillée et les schémas Mermaid du labo vivent dans `docs/` (source unique du labo, structurée en entonnoir : *En clair → Déployer → `???` Sous le capot*).
- **mise** : versions des outils (`[tools]`) et commandes (`[tasks]`) dans `mise.toml`. Les opérations par étape passent par les tâches génériques (`mise run plan|apply|ansible|verify|proof|up <step>`, `mise run ssh [host|step]`, `mise run forget-key <host|step>`) via `infra/bin/lab` ; les tâches spécifiques ou globales gardent un nom dédié (`firewall:open-f21`, `firewall:open-f22`, `backup:web`, `backup:restore-proof`, `files:web`, `files:samples`, `supervision:web`, `siem:web`, `nextcloud:web`, `nextcloud:agents`, `nextcloud:test-proof`, `nextcloud:android`, `ia:web`, `ia:agents`, `ia:test-proof`, `lab:up`, `lab:test-proof`, `report:pdf`, `docs:build`). La chaîne SSH n'est décrite qu'à un seul endroit : `infra/ssh_config`.
- **Accès** : pas d'adresse publique ni de port ouvert sur Internet ; sortie par Cloud NAT. SSH par IAP seulement ; le reste (libvirt, Ansible, Cockpit, consoles des VM) passe par ce SSH via `infra/ssh_config`.
- **Contrôles** : chaque rôle Ansible a un `tasks/verify.yml` en lecture seule, lancé par un play marqué `verify` à la fin du playbook (`mise run verify <step>`). `mise run proof <step>` enregistre leur sortie dans `report/preuves/<step>-verify.txt`, à committer.
- Cockpit sert à regarder et à démarrer ou arrêter les VM ; créer ou modifier une VM reste le travail du code.

## Rapport

- **Typst** (`report/`), document de référence : le contenu s'y travaille directement. Compiler avec `mise run report:pdf` (sortie dans `report/build/`, ignoré par Git) ; `report:check` avant le rendu.
- **Risques, mesures et tests** dans `report/data/*.yaml`, jamais en tableau dans les sections : `report/tracabilite.typ` génère les tableaux et échoue si les données se contredisent. `report:check` ajoute la règle du sujet : chaque mesure a au moins un test réussi.
- **Captures et preuves** : `#capture("fichier.png", [légende])` pour `report/captures/`, `#preuve("fichier.txt", [légende])` pour `report/preuves/`. Une capture absente s'affiche « à compléter » (liste tenue par `report:index`).
- Consigne du sujet : chaque mesure est justifiée par un risque et **doit être testée** ; une mesure non réalisable est expliquée avec une compensation.
- Les notes de risque décrivent la **situation constatée par l'audit**, avant traitement.

## Contexte fictif retenu

- **Vino Veritas**, négociant en vins à Bordeaux, 30 collaborateurs, site unique (bureaux + chai). Services : Direction, RH, Comptabilité, Informatique, Commercial, Logistique.
- Enjeux : disponibilité en **novembre-décembre**, confidentialité du **fichier clients / tarifs** et des **données RH**, intégrité face à la **fraude au RIB**.
- Point de départ : un **audit défavorable** (comptes partagés, utilisateurs admins, NAS ouvert à tous, sauvegarde USB jamais testée).
- Commerciaux itinérants : consultation des fichiers par Nextcloud, en lecture seule. Hors périmètre : VPN et sécurité des portables.
- Domaine AD `vinoveritas.local` ; adressage `10.50.0.0/16` ; VLAN 10 ADMIN, 20 SERVEURS, 30 POSTES, 40 SAUVEGARDE, 60 DMZ (50 réservé au VPN NOMADES).
- Machines : FW01 (pare-feu, Debian 13, nftables) ; DC01 (Samba AD DC) et FS01 (Samba, membre du domaine) sous **Debian 13** ; CLIENT01 sous **Ubuntu Desktop** ; ADMIN01, BACKUP01, SIEM01 (Wazuh), SUPERVISION01 (Zabbix), PORTAIL01, NEXTCLOUD01, IA01 (Ollama, Open WebUI) et la VM Open vSwitch sous **Debian 13**, hors domaine.
- **Écart au sujet** : le sujet prévoit pfSense, Windows Server 2022 (DC01, FS01) et Windows 11 (CLIENT01) ; l'auteur les a remplacés par choix (FW01, Samba, Ubuntu). L'écart est documenté dans le rapport (`contexte.typ` et mission 2).

### Identifiants (stables, ne pas renuméroter sans tout mettre à jour)

| Préfixe | Signification | Défini dans |
|---|---|---|
| `A1`… | Actifs | Mission 1 |
| `D1`… | Données | Mission 1 |
| `M1`… | Menaces (M1–M6 imposées par le sujet, M7 à M10 ajoutées) | Mission 1 |
| `R1`… | Risques (matrice vraisemblance × impact) | Mission 1, `report/data/risques.yaml` |
| `F1`… / `X1`… | Flux autorisés / refusés | Mission 2 |
| `T1`… | Tests, numérotés par mission | `report/data/tests.yaml` |

Quand un identifiant change dans une mission, vérifier les autres sections et les données, et signaler les incohérences.

### Plages réservées, à ne pas chevaucher

`10.50.0.0/16` (labo), `192.168.206.0/24` (réseau `nat` libvirt), `10.10.0.0/24` (sous-réseau GCP de l'hôte).

## Points de vigilance

- **Debian partout sauf CLIENT01 (Ubuntu Desktop)**. L'administration se fait en SSH depuis ADMIN01 ; l'annuaire s'administre avec `samba-tool` sur DC01.
- **Noms de machines explicites** (ADMIN01, BACKUP01), pas d'abréviations comme ADM ou BKP.
- **Le labo tourne sur KVM/libvirt dans une VM Google Cloud (virtualisation imbriquée), pas sous VMware** : le sujet parle de VMware, la mission 2 explique l'équivalence (réseaux libvirt isolés à la place des LAN Segments).
- **L'hôte KVM est la maquette du TP, pas un actif** de l'entreprise : ne pas l'inventorier ni raisonner sur des risques propres à la VM. Open vSwitch, lui, représente un vrai commutateur et reste un actif.
