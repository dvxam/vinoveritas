# vinoveritas

Le TP « Sécurisation d'une infrastructure Windows » (IRIS) au complet : le rapport et le labo qui le met en œuvre, dans un seul dépôt.

Il remplace deux dépôts, repris ici étape par étape :

- `vinoveritas-book` : le rapport (brouillons, LaTeX, Typst) ;
- `vinoveritas-lab` : le labo (OpenTofu, Ansible), qui tournait sur un serveur dédié OVH.

Le labo tourne maintenant sur **Google Cloud** (projet `vinoveritas-1312`) : une VM Debian 13 avec la virtualisation imbriquée, qui fait tourner KVM/libvirt comme le serveur OVH le faisait.

## Structure

```
report/         rapport du TP en Typst : document de référence
  rapport_tp_windows.typ   mise en page, page de titre, inclusion des sections
  macros.typ               fonctions partagées (tableaux, niveaux de risque, captures)
  sections/                une section par fichier (contexte, mission1 à mission8, annexes)
infra/
  bin/lab-ssh   ssh par IAP, avec les options de mise.toml, pour les outils qui demandent une commande ssh
  modules/      modules OpenTofu communs aux étapes (debian_vm : VM Debian 13 configurée par cloud-init)
  1-host/       VM hôte du labo sur GCP
    tofu/       ressources GCP : réseau, Cloud NAT, pare-feu, VM (OpenTofu, provider google)
    ansible/    configuration de l'intérieur de la VM : libvirt, image Debian de base, Cockpit (Ansible)
  2-network/    réseaux du labo
    tofu/       dans libvirt : réseau nat, segments isolés, pool de disques, VM OVS (provider libvirt)
    ansible/    Open vSwitch dans la VM OVS ; contrôles des réseaux sur l'hôte
  3-pfsense/    pare-feu et routeur du labo
    tofu/       la VM pfSense dans libvirt (provider libvirt)
    ansible/    ISO sur l'hôte (installation, amorçage) ; configuration de pfSense (pfsensible.core)
```

Chaque étape de `infra/` sépare ce qu'OpenTofu crée (`tofu/`) de ce qu'Ansible configure (`ansible/`). À venir, au fil des étapes : les autres VM du labo.

## Architecture (étape 1)

```mermaid
flowchart LR
    mac["Mac<br/>tofu, ansible, gcloud, ssh"]

    subgraph gcp["GCP · projet vinoveritas-1312 · europe-west9"]
        subgraph vpc["VPC lab · sous-réseau host 10.10.0.0/24"]
            host["lab-vm-host<br/>Debian 13, n2-highmem-8<br/>virtualisation imbriquée<br/>KVM/libvirt, Cockpit 127.0.0.1:9090"]
        end
        iap["IAP<br/>35.235.240.0/20"]
        nat["Cloud NAT<br/>sortie Internet"]
        gcs["bucket GCS<br/>état OpenTofu"]
    end

    mac -- "SSH par IAP<br/>(ansible, tunnel Cockpit)" --> iap -- "22/tcp" --> host
    host -- "sortant seulement" --> nat
    mac -- "tofu (état)" --> gcs
```

- **Pas d'adresse publique** : la VM sort sur Internet par Cloud NAT et n'est joignable par aucun port depuis Internet.
- **SSH seulement par IAP** (remplace le tunnel WireGuard du serveur OVH) : IAP vérifie le compte Google avant d'ouvrir le tunnel, puis le pare-feu du VPC n'accepte le port 22 que depuis la plage d'IAP. Tout le reste est refusé en entrée. Les accès suivants (libvirt, Ansible, consoles des VM, machines du labo) passeront par ce même SSH (`ProxyJump`, redirections de ports).
- **Compte `debian`**, comme sur le serveur OVH, avec la clé SSH du Mac (métadonnées de la VM, OS Login désactivé).
- **Compte de service dédié** pour la VM, limité à l'écriture des journaux et des métriques.
- **Dimensionnement** : les VM du labo totalisent environ 26 Gio de RAM (SIEM01 8, DC01, FS01 et CLIENT01 4 chacune, pfSense et ADMIN01 2…). `n2-highmem-8` donne 8 vCPU et 64 Gio : de la marge pour l'hôte et les VM à venir (BACKUP01). La virtualisation imbriquée impose une série Intel (N1, N2, C2, C3, C4) : `variables.tf` le vérifie.
- **KVM/libvirt** (rôle `libvirt`) : QEMU, libvirt, UEFI (`ovmf`), TPM 2.0 émulé (`swtpm-tools`, pour Windows 11), `xorriso` pour les ISO d'installation, `nftables` pour le NAT du réseau `nat` (étape 2). Le compte `debian` pilote libvirt sans `sudo` (groupes `libvirt` et `kvm`).
- **Image de base** (rôle `images`) : l'image cloud de Debian 13, téléchargée par l'hôte dans `/var/lib/libvirt/images/base/`, somme SHA-512 vérifiée. Elle ne passe donc pas par le tunnel IAP. Téléchargée une fois, jamais remplacée : les disques des VM Debian s'appuient dessus (fichier de base qcow2), et une image plus récente sous eux les corromprait.
- **Cockpit** (rôle `cockpit`) pour voir les VM, ouvrir leur console dans le navigateur, les démarrer et les arrêter. Il n'écoute que sur `127.0.0.1` : on l'atteint par un tunnel SSH, donc par IAP. Paquets des backports, comme Cockpit le conseille pour Debian, sans les recommandations (le paquet `cockpit` complet installerait NetworkManager).
- **Disque de 250 Go** (`pd-balanced`) : il porte aussi le pool libvirt (images, ISO Windows, disques des VM). Recréer la VM efface tout le labo.

## Réseaux du labo (étape 2)

```mermaid
flowchart TB
    mac["Mac<br/>tofu, ansible"]

    subgraph host["lab-vm-host · KVM/libvirt"]
        nat["réseau nat 192.168.206.0/24<br/>(le réseau de l'école : NAT vers Internet)"]
        ovs["VM OVS (Debian 13)<br/>pont br0, mgmt 10.50.10.2 (VLAN 10)"]
        trunk["seg-trunk<br/>(vers pfSense, étape suivante)"]
        segs["seg-admin · seg-dc · seg-fs · seg-siem<br/>seg-cli · seg-backup"]
    end

    mac -- "IAP, puis SSH (ProxyCommand)" --> host
    ovs -- "192.168.206.2 (temporaire)" --- nat
    ovs == "trunk 802.1Q" === trunk
    ovs -- "ports d'accès<br/>VLAN 10, 20, 30, 40" --- segs
```

- **Réseau `nat`** (`192.168.206.0/24`, hôte en `.1`, DHCP de `.100` à `.199`) : le réseau de l'école du sujet. libvirt le traduit derrière l'adresse de l'hôte (règles nftables), qui sort par Cloud NAT. MTU de 1460, celle du réseau GCP.
- **Un segment isolé par machine** (`seg-admin`, `seg-dc`, `seg-fs`, `seg-siem`, `seg-cli`, `seg-backup`) et `seg-trunk` vers pfSense : des ponts sans adresse sur l'hôte, sans DHCP ni sortie, l'équivalent des LAN Segments de VMware. Le pont ne filtre pas les VLAN : `seg-trunk` transporte les trames étiquetées.
- **Pool `lab`** (`/var/lib/libvirt/images/lab`) : les disques des VM.
- **VM OVS** (module `infra/modules/debian_vm`, 1 vCPU, 1 Gio, 8 Gio de disque) : une carte par segment, aux adresses MAC fixes (`02:50:00:00:01:xx`), et une carte temporaire sur `nat` en `192.168.206.2`, par laquelle Ansible la configure et qui reçoit les paquets. Compte `debian`, avec la clé SSH du Mac.
- **Open vSwitch** (rôle `ovs`) : chaque carte prend le nom de son segment (fichiers `.link`, par adresse MAC, appliqués au redémarrage) ; pont `br0` avec `seg-trunk` en trunk, un port d'accès par segment dans son VLAN, et un port interne `mgmt` en VLAN 10 (`10.50.10.2/24`, route vers `10.50.0.0/16` par pfSense). Les ports sont posés par `ovs-vsctl` : la collection `openvswitch.openvswitch` n'est plus maintenue.
- **Accès** : OpenTofu pilote libvirt par SSH (`qemu+sshcmd://lab-vm-host/system`), en lançant `infra/bin/lab-ssh`, qui reprend les options IAP de `mise.toml`. Ansible joint la VM OVS par le même chemin, en rebond sur l'hôte (`ProxyCommand`).
- Les segments et les adresses MAC d'OVS sont écrits deux fois : `tofu/network.tf` (réseaux, cartes) et `ansible/group_vars/all.yml` (ports, avec leur VLAN). Les modifier ensemble.

## pfSense (étape 3)

```mermaid
flowchart LR
    mac["Mac<br/>tofu, ansible"]

    subgraph host["lab-vm-host · KVM/libvirt"]
        nat["réseau nat<br/>(l'école)"]
        pf["pfSense CE 2.7.2<br/>em0 WAN (DHCP)<br/>em1 trunk : em1.10 à em1.40"]
        ovs["VM OVS<br/>mgmt 10.50.10.2"]
    end

    mac -- "IAP, hôte, puis OVS (ProxyCommand)" --> ovs
    ovs -- "VLAN 10 : SSH 10.50.10.1" --> pf
    pf -- "WAN, NAT sortant" --- nat
    pf == "seg-trunk 802.1Q" === ovs
```

- **VM `pfsense`** (2 vCPU, 2 Gio, disque vide de 16 Gio) : cartes e1000, `em0` sur `nat` (le WAN, en DHCP, comme le réseau de l'école) et `em1` sur `seg-trunk` (MAC `02:50:00:00:00:00` et `:01`). **ACPI et APIC** activés : le provider ne les met pas, et sans eux FreeBSD ne voit aucune carte réseau sur une machine q35.
- **Supports** (rôle `media`, sur l'hôte, dans `/var/lib/libvirt/images/media/`) : l'ISO de pfSense CE 2.7.2, dernière version CE publiée en ISO, téléchargée par l'hôte (somme SHA-256 vérifiée) puis décompressée ; et un petit **ISO d'amorçage** (label `BOOTSTRAP`) construit avec `xorriso`. Les deux sont branchés sur la VM, qui démarre sur l'ISO d'installation tant que son disque est vide.
- **Installation à la console** (voir *Premier lancement*), puis une seule commande, dans le shell que propose l'installeur à la fin : elle copie `bootstrap.php` dans le système installé. Au premier démarrage, ce script part de la configuration d'usine et n'y pose que ce qu'il faut à Ansible : WAN `em0` en DHCP (MTU 1460, celle du réseau GCP), VLAN 10 sur `em1`, interface ADMIN `em1.10` en `10.50.10.1/24` sans DHCP, SSH par clé seule avec la clé du Mac. Il s'efface ensuite. Les menus de la console (affectation des interfaces, VLAN, adresse, SSH) ne servent donc plus.
- **Accès d'Ansible** : l'hôte n'a pas d'adresse dans le labo. Ansible passe par la VM OVS (`192.168.206.2`), dont le port `mgmt` est dans le VLAN 10, puis joint pfSense sur son interface ADMIN, comme le veut le flux F13. Compte `admin`, Python de pfSense (`/usr/local/bin/python3.11`).
- **Configuration** (rôle `pfsense`, collection `pfsensible.core`, installée par mise dans `infra/3-pfsense/ansible/collections/`) : nom, fuseau ; WAN ; VLAN 20, 30, 40 et interfaces SERVEURS, POSTES, SAUVEGARDE (le LAN de l'amorçage est ADMIN) ; **DHCP** sur POSTES (`.100` à `.199`, DNS = DC01) ; **résolveur DNS** sur ADMIN, SERVEURS et SAUVEGARDE ; **NAT sortant** automatique, qui couvre les quatre zones ; journaux vers SIEM01 ; alias et une règle par flux autorisé de la mission 2 (F21 et F22 désactivées) ; règles « allow all » d'usine supprimées, la règle anti-blocage reste.
- **Mot de passe** de l'interface web : aléatoire, créé au premier lancement dans `infra/3-pfsense/ansible/secrets/pfsense-admin-password` (ignoré par Git). Python 3.13 ne sait pas faire de hash bcrypt sans bibliothèque en plus : c'est le PHP de pfSense qui le calcule.
- Le plan d'adressage est dans `ansible/group_vars/all.yml`, les données de pfSense (zones, alias, règles) dans `ansible/host_vars/pfsense.yml`.

Une fois pfSense en place, les VM des étapes suivantes peuvent sortir par lui dès leur création (dans la limite des règles), sans lien temporaire sur `nat`.

## Prérequis (Mac)

- [mise](https://mise.jdx.dev) (`brew install mise`, puis l'[activer dans le shell](https://mise.jdx.dev/getting-started.html)). Depuis le dépôt, `mise install` installe les versions d'OpenTofu et d'Ansible fixées dans `mise.toml`. Ansible passe par uv, lui aussi installé par mise, qui télécharge le Python qu'il faut (3.13 au moins ; celui de macOS est trop ancien) : ni pipx ni Python à installer à part.
- Le [SDK gcloud](https://cloud.google.com/sdk/docs/install), installé à part : SSH par IAP s'en sert aussi hors du dépôt.
- Un compte Google avec les droits sur le projet (propriétaire, ou au moins administrateur Compute, IAM et Service Usage, et utilisateur de tunnel IAP).
- Une clé SSH `~/.ssh/id_ed25519.pub` (autre chemin : `ssh_public_key_path` dans `terraform.tfvars`).

## Commandes

Chaque étape se lance par une tâche mise, définie dans `mise.toml`, depuis n'importe quel dossier du dépôt :

```bash
mise tasks
```

| Tâche | Ce qu'elle fait |
|---|---|
| `mise run host:plan` | Étape 1, OpenTofu : ce qui changerait sur GCP |
| `mise run host:apply` | Étape 1, OpenTofu : crée ou met à jour la VM hôte |
| `mise run host:ansible` | Étape 1, Ansible : configure la VM hôte (libvirt, Cockpit) |
| `mise run host:proof` | Étape 1 : contrôles, sortie enregistrée comme preuve du rapport |
| `mise run host:verify` | Étape 1 : contrôles en lecture seule |
| `mise run host:up` | Étape 1 : `host:apply`, `host:ansible` puis `host:proof`, dans l'ordre |
| `mise run host:forget-key` | Étape 1 : oublie la clé d'hôte SSH de la VM, après l'avoir recréée |
| `mise run network:plan` | Étape 2, OpenTofu : ce qui changerait dans libvirt |
| `mise run network:apply` | Étape 2, OpenTofu : crée ou met à jour les réseaux, le pool et la VM OVS |
| `mise run network:ansible` | Étape 2, Ansible : configure Open vSwitch dans la VM OVS |
| `mise run network:proof` | Étape 2 : contrôles, sortie enregistrée comme preuve du rapport |
| `mise run network:verify` | Étape 2 : contrôles en lecture seule |
| `mise run network:up` | Étape 2 : `network:apply`, `network:ansible` puis `network:proof`, dans l'ordre |
| `mise run network:ssh` | Étape 2 : SSH sur la VM OVS, en rebond sur l'hôte |
| `mise run network:forget-key` | Étape 2 : oublie la clé d'hôte SSH de la VM OVS, après l'avoir recréée |
| `mise run pfsense:media` | Étape 3, Ansible : télécharge l'ISO de pfSense et construit l'ISO d'amorçage sur l'hôte |
| `mise run pfsense:plan` | Étape 3, OpenTofu : ce qui changerait dans libvirt |
| `mise run pfsense:apply` | Étape 3, OpenTofu : crée ou met à jour la VM pfSense |
| `mise run pfsense:ansible` | Étape 3, Ansible : attend que pfSense soit installé, puis le configure |
| `mise run pfsense:proof` | Étape 3 : contrôles, sortie enregistrée comme preuve du rapport |
| `mise run pfsense:verify` | Étape 3 : contrôles en lecture seule |
| `mise run pfsense:up` | Étape 3 : `pfsense:media`, `pfsense:apply`, `pfsense:ansible` puis `pfsense:proof`, dans l'ordre |
| `mise run pfsense:ssh` | Étape 3 : SSH sur pfSense (compte `admin`, menu de la console), en rebond sur l'hôte et OVS |
| `mise run pfsense:forget-key` | Étape 3 : oublie la clé d'hôte SSH de pfSense, après l'avoir recréé |
| `mise run lab:up` | Toutes les étapes dans l'ordre (`host:up`, `network:up`, `pfsense:up`) |
| `mise run lab:proof` | Contrôles de toutes les étapes, sorties enregistrées comme preuves (`host:proof`, `network:proof`, `pfsense:proof`) |
| `mise run ssh` | SSH sur la VM hôte (avec une commande en argument : la lance sur la VM) |
| `mise run cockpit` | Tunnel vers Cockpit |
| `mise run start`, `mise run stop` | Démarre ou arrête la VM hôte |
| `mise run report:pdf` | Rapport : compile `report/build/rapport.pdf` |
| `mise run report:watch` | Rapport : recompile le PDF à chaque modification |
| `mise run report:md` | Rapport : exporte `report/build/rapport.md` |
| `mise run report:check` | Rapport : échoue si une mesure n'a aucun test réussi |
| `mise run report:index` | Rapport : liste les captures et les preuves présentes (lancée par les tâches `report:*`) |

Les arguments en plus vont à la dernière commande de la tâche, par exemple `mise run host:ansible --check --diff`.

## Rapport

Le rapport est écrit en [Typst](https://typst.app), dans `report/` : c'est le document de référence. Les brouillons Markdown et la version LaTeX de `vinoveritas-book` ne sont plus tenus à jour. Les fichiers produits vont dans `report/build/`, ignoré par Git.

Typst n'exporte pas en Markdown : `report:md` passe par son export HTML, encore expérimental (`--features html`), puis par pandoc. Les tableaux et le texte sortent bien ; les titres, la table des matières et les schémas (cetz) moins, parce que leur mise en page est faite pour le PDF.

La CI GitHub Actions (`.github/workflows/report.yml`) compile le PDF et le Markdown à chaque push qui touche `report/` ou `mise.toml`, et les publie en artefact `rapport` sur la page de l'exécution (onglet Actions). On peut aussi la lancer à la main (« Run workflow »).

### Charte graphique

La mise en page (polices, couleurs, titres, tableaux, schémas, page de titre) est dans `report/charte.typ` ; `macros.typ` y lit les couleurs et les tailles. Le texte est en Source Sans 3 et le code en Source Code Pro (Adobe, licence SIL OFL), fournies dans `report/fonts/` pour un rendu identique partout : les tâches `report:*` passent `--font-path fonts` à Typst.

### Risques, mesures et tests

Les risques, les mesures et les tests ne sont pas écrits dans les sections, mais dans `report/data/` :

| Fichier | Contenu |
|---|---|
| `risques.yaml` | Risques R1… : menace, actifs, vraisemblance et impact |
| `mesures.yaml` | Mesures, par ordre de priorité : risques traités, actions, risque résiduel |
| `tests.yaml` | Tests de chaque mission : commande, résultat attendu, statut (`ok`, `a-prouver`, `a-faire`, `ko`), mesures vérifiées |

`report/tracabilite.typ` en tire les tableaux du rapport (matrice des risques, plan de traitement, tests des missions 3 à 5, cahier de recette et matrice de traçabilité de la mission 8, avancement de la synthèse). La compilation échoue si les données se contredisent : identifiant en double, risque ou mesure inconnu, risque sans mesure (sauf risque accepté), statut inconnu. `mise run report:check` ajoute la règle du sujet, « chaque mesure doit être testée » : elle échoue tant qu'une mesure n'a aucun test réussi. Elle sert avant le rendu ; la CI ne la lance pas.

### Captures et preuves

Typst ne sait pas tester si un fichier existe : `report:index` liste `report/captures/` et `report/preuves/` dans `report/build/fichiers.json`. Une capture ou une preuve absente s'affiche comme un cadre « à compléter ».

- **Captures** : les images se rangent dans `report/captures/`, et s'affichent avec `#capture("fichier.png", [légende])`.
- **Preuves** : la sortie des contrôles du labo, enregistrée par une tâche mise, puis affichée telle quelle avec `#preuve("fichier.txt", [légende])`. Pour l'étape 1 :

```bash
mise run host:proof
```

Elle lance les mêmes contrôles que `host:verify` et écrit leur sortie dans `report/preuves/host-verify.txt`, à committer. De même pour l'étape 2, `mise run network:proof` écrit `report/preuves/network-verify.txt`, et pour l'étape 3, `mise run pfsense:proof` écrit `report/preuves/pfsense-verify.txt`. `mise run lab:proof` les régénère toutes, étape par étape.

## Versions et changelog

Versions en [semver](https://semver.org/lang/fr/), tags, `CHANGELOG.md` et releases GitHub produits par [semantic-release](https://semantic-release.gitbook.io/) (`.github/workflows/release.yml`, configuration dans `.releaserc.json`) à partir des messages de commit, écrits en [Conventional Commits](https://www.conventionalcommits.org/fr/) :

| Préfixe | Effet sur la version |
|---|---|
| `feat:` | mineure (1.1.0 → 1.2.0) |
| `fix:`, `perf:` | correctif (1.1.0 → 1.1.1) |
| `feat!:` ou `BREAKING CHANGE:` | majeure (1.1.0 → 2.0.0) |
| `docs:`, `ci:`, `chore:`, `refactor:` | aucun |

Une portée précise ce qui change : `feat(report): …` pour le rapport, `feat(host): …` pour l'étape 1, `feat(network): …` pour l'étape 2, `feat(pfsense): …` pour l'étape 3.

Fonctionnement :

1. Les pull requests visent `main` et sont fusionnées par **squash** : leur titre devient le commit lu par semantic-release. Le workflow `pr-title.yml` vérifie qu'il suit Conventional Commits.
2. À chaque fusion dans `main`, si un commit le justifie, semantic-release calcule la version suivante, crée le tag (`v1.0.0`…), ajoute ses notes à `CHANGELOG.md` (commit `chore(release): …` poussé sur `main`) et publie la release GitHub, avec le rapport en pièce jointe (`rapport-v1.0.0.pdf` et `.md`).

Réglages du dépôt, à faire une fois dans *Settings* : `main` comme branche par défaut ; dans *General → Pull Requests*, n'autoriser que le *squash merge*, avec le titre de la pull request comme message. Si `main` est protégée, la protection doit laisser GitHub Actions y pousser le commit du changelog.

## Premier lancement

Une seule fois : connexion, puis bucket de l'état OpenTofu (un `backend` ne peut pas le créer lui-même).

```bash
gcloud auth login
```

```bash
gcloud auth application-default login
```

```bash
gcloud config set project vinoveritas-1312
```

```bash
gcloud storage buckets create gs://vinoveritas-1312-tofu-state --location=europe-west9 --uniform-bucket-level-access --public-access-prevention
```

```bash
gcloud storage buckets update gs://vinoveritas-1312-tofu-state --versioning
```

Puis la VM :

```bash
mise run host:apply
```

Committer ensuite le fichier `.terraform.lock.hcl` créé par `tofu init`.

La connexion SSH par IAP est décrite une seule fois, dans `mise.toml` (`[vars]`, avec le projet et la zone dans `[env]`) : les tâches mise et l'inventaire Ansible s'en servent, sans rien demander à `~/.ssh/config`. Ansible se lance donc par mise, ou dans un shell où mise est activé.

SSH accepte d'office la clé d'hôte d'une VM qu'il ne connaît pas encore (`StrictHostKeyChecking accept-new`) : IAP a déjà authentifié l'instance. Il refuse en revanche une clé qui a changé : après avoir recréé la VM, lancer `mise run host:forget-key`.

Puis l'intérieur de la VM :

```bash
mise run host:ansible
```

Puis les réseaux du labo et la VM OVS (l'hôte doit tourner) :

```bash
mise run network:apply
```

Committer le fichier `.terraform.lock.hcl` de `infra/2-network/tofu/`, puis configurer Open vSwitch (la VM redémarre une fois, pour renommer ses cartes) :

```bash
mise run network:ansible
```

Puis pfSense. D'abord les ISO sur l'hôte (le premier lancement télécharge l'ISO de pfSense, environ 400 Mo), puis la VM :

```bash
mise run pfsense:media
```

```bash
mise run pfsense:apply
```

Committer le fichier `.terraform.lock.hcl` de `infra/3-pfsense/tofu/` s'il a changé. La VM démarre sur l'ISO d'installation. Ouvrir sa console (`mise run cockpit`, page *Machines*, `pfsense`, *Console*) et installer :

1. accepter la licence, choisir *Install*, garder le clavier par défaut ;
2. partitionnement *Auto (UFS)*, sur le disque `ada0` de 16 Gio (pas le ZFS : déconseillé sous 8 Gio de RAM), disque entier, puis valider ;
3. à la fin, quand l'installeur propose d'ouvrir un shell (*Shell*, ou *Yes* à « open a shell… manual modifications »), l'accepter et taper :

```
mkdir /tmp/b; mount_cd9660 /dev/iso9660/BOOTSTRAP /tmp/b; sh /tmp/b/bootstrap.sh
```

4. taper `exit`, puis choisir *Reboot*. Au démarrage, pfSense affiche `Lab bootstrap applied`, puis son menu avec le WAN en `192.168.206.x` et ADMIN en `10.50.10.1`.

Si l'installeur ne propose pas de shell : laisser redémarrer, choisir `8) Shell` dans le menu de la console (si pfSense demande d'abord d'affecter les interfaces : pas de VLAN, WAN `em0`, LAN `em1`), taper la même commande, puis `reboot`.

Ensuite la configuration :

```bash
mise run pfsense:ansible
```

Elle installe la collection `pfsensible.core`, puis attend jusqu'à une heure que pfSense réponde en SSH : elle peut donc être lancée juste après `pfsense:apply`, pendant l'installation. Les contrôles et la preuve :

```bash
mise run pfsense:proof
```

Ensuite, pour tout relancer d'un coup :

```bash
mise run lab:up
```

Les étapes s'enchaînent dans l'ordre et s'arrêtent à la première erreur. Chaque `tofu apply` affiche son plan et attend `yes` : c'est le moment de le relire (toute autre réponse arrête la chaîne). Les contrôles de chaque étape tournent à la fin de celle-ci et réécrivent ses preuves dans `report/preuves/`. `mise run host:up` ou `mise run network:up` relancent une seule étape.

## Cockpit

Une seule fois, un mot de passe pour le compte `debian` (Cockpit ne se connecte que par mot de passe ; SSH reste en clé seule) :

```bash
mise run ssh sudo passwd debian
```

Puis, à chaque fois, le tunnel :

```bash
mise run cockpit
```

La commande ne rend pas la main : c'est normal, le tunnel reste ouvert tant qu'elle tourne. Pendant ce temps, ouvrir https://localhost:9090 (certificat auto-signé) ; Ctrl-C ferme le tunnel. Cockpit sert à regarder, ouvrir les consoles, démarrer et arrêter les VM ; les créer ou les modifier reste le travail du code (étapes suivantes), qui défairait des changements faits à la main.

## Contrôles

Contrôles en lecture seule de libvirt (KVM présent, `virsh` sans `sudo`), de l'image de base (présente) et de Cockpit (écoute sur `127.0.0.1` seulement, répond) :

```bash
mise run host:verify
```

Étape 2 : sur l'hôte, chaque réseau est actif et démarre avec lui, `nat` fait du NAT, l'hôte n'a aucune adresse sur les segments ; dans OVS, chaque carte et `mgmt` sont des ports de `br0` dans leur VLAN (le trunk sans), les cartes sont actives, `mgmt` est un port interne avec son adresse :

```bash
mise run network:verify
```

Étape 3 : sur l'hôte, les deux ISO sont là, celui d'amorçage avec le label `BOOTSTRAP` ; dans pfSense, le WAN a une adresse du réseau `nat` et sa MTU, la route par défaut passe par l'hôte, chaque zone a sa passerelle sur son VLAN, DHCP (plage de POSTES, DNS = DC01) et résolveur DNS tournent, chaque règle active de la matrice est chargée et ni F21, ni F22, ni les « allow all » ne le sont, les quatre zones sortent par le NAT, SSH n'accepte que les clés, les journaux partent vers SIEM01, le script d'amorçage s'est effacé :

```bash
mise run pfsense:verify
```

Connexion : `mise run ssh` (ou `tofu output -raw ssh_command` depuis `infra/1-host/tofu/`, qui passe par `gcloud compute ssh`).

## Coût

La VM est facturée tant qu'elle tourne ; le disque, tout le temps ; Cloud NAT, à l'heure et au volume sortant (téléchargement des ISO Windows). L'arrêter quand on ne travaille pas :

```bash
mise run stop
```

```bash
mise run start
```

## Secrets

Rien de sensible n'est versionné (voir `.gitignore`). Le mot de passe de l'interface web de pfSense est dans `infra/3-pfsense/ansible/secrets/`, créé au premier lancement de `pfsense:ansible`. L'état OpenTofu est dans le bucket GCS (versionné, privé), plus sur le Mac. Les identifiants GCP sont ceux de `gcloud auth application-default login`.
