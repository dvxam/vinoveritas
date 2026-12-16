# Étape 1 — Hôte GCP (`infra/1-host`)

L'étape 1 provisionne sur Google Cloud la VM hôte **Debian 13** (`lab-vm-host`) équipée de la virtualisation imbriquée, puis y installe KVM/libvirt, les images cloud de base (Debian 13, Ubuntu 26.04 pour CLIENT01) et Cockpit.

## Prérequis (poste Mac)

- **[mise](https://mise.jdx.dev)** (`brew install mise`, puis [activation dans le shell](https://mise.jdx.dev/getting-started.html)). Depuis le dépôt, `mise install` installe les versions exactes d'OpenTofu, `uv`, Ansible, Typst et Pandoc fixées dans `mise.toml`. Ansible passe par `uv`, qui télécharge un Python récent (≥ 3.13, celui de macOS étant trop ancien) : ni `pipx` ni Python supplémentaire à installer.
- **[SDK gcloud](https://cloud.google.com/sdk/docs/install)**, installé à part (utilisé aussi par SSH via IAP hors du dépôt).
- Un **compte Google** disposant des droits sur le projet `vinoveritas-1312` (propriétaire, ou au moins administrateur Compute, IAM et Service Usage, et utilisateur de tunnel IAP).
- Une **clé SSH** `~/.ssh/id_ed25519.pub` (autre chemin possible via `ssh_public_key_path` dans `terraform.tfvars`).

## Conception technique

### Ressources GCP (`infra/1-host/tofu/`)

- **Pas d'adresse publique** : la VM sort sur Internet par **Cloud NAT** et n'expose aucun port vers Internet.
- **SSH uniquement par IAP** : Identity-Aware Proxy authentifie le compte Google avant d'ouvrir le tunnel ; le pare-feu VPC n'accepte le port `22/tcp` que depuis la plage IAP (`35.235.240.0/20`). Tout le reste est refusé en entrée.
- **Compte `debian`** : même compte que sur l'ancien serveur OVH, avec la clé SSH du Mac en métadonnées (OS Login désactivé).
- **Compte de service dédié** pour la VM, limité à l'écriture des journaux et des métriques.
- **Dimensionnement** : `SIEM01` (Wazuh, 8 Gio) est la VM la plus gourmande ; `CLIENT01` porte un bureau Ubuntu ; `FW01`, `OVS`, `ADMIN01`, `DC01` et `FS01` sont des Debian sans interface graphique. Le type `n2-highmem-8` (8 vCPU, 64 Gio de RAM) laisse de la marge pour l'hôte et les VM suivantes (`BACKUP01`). La virtualisation imbriquée impose une série Intel (`n1`, `n2`, `c2`, `c3`, `c4`), validée dans `variables.tf`.
- **Disque de 250 Go** (`pd-balanced`) : il héberge également le pool libvirt (images de base, disques des VM).

!!! warning "Attention à la recréation"
    Le disque système porte le pool libvirt complet : recréer `lab-vm-host` efface l'ensemble du labo.

### Configuration interne (`infra/1-host/ansible/`)

| Rôle Ansible | Contenu |
|---|---|
| `libvirt` | QEMU, libvirt, UEFI (`ovmf`), TPM 2.0 émulé (`swtpm-tools`, piste pour déverrouiller LUKS sur FS01), `xorriso` (ISO d'installation), `nftables` (NAT du réseau `nat` à l'étape 2). Le compte `debian` appartient aux groupes `libvirt` et `kvm` (pilotage sans `sudo`). |
| `images` | Téléchargement des images cloud directement par l'hôte dans `/var/lib/libvirt/images/base/` (hors tunnel IAP), avec vérification de la somme de contrôle : Debian 13 (SHA-512) pour toutes les VM, Ubuntu 26.04 (SHA-256) pour CLIENT01. Téléchargées une fois et jamais remplacées : les disques qcow2 des VM s'appuient dessus comme *backing file*. |
| `cockpit` | Interface web d'observation et de console des VM, installée depuis les backports Debian sans les paquets recommandés (évite l'installation de NetworkManager). Écoute uniquement sur `127.0.0.1:9090`. |

## Premier lancement

### 1. Authentification GCP et bucket d'état OpenTofu

À exécuter **une seule fois** (un `backend` OpenTofu ne peut pas créer son propre bucket) :

```bash
gcloud auth login
gcloud auth application-default login
gcloud config set project vinoveritas-1312
gcloud storage buckets create gs://vinoveritas-1312-tofu-state \
  --location=europe-west9 \
  --uniform-bucket-level-access \
  --public-access-prevention
gcloud storage buckets update gs://vinoveritas-1312-tofu-state --versioning
```

### 2. Déploiement de la VM hôte

```bash
mise run host:apply
```

Committer ensuite le fichier `.terraform.lock.hcl` créé dans `infra/1-host/tofu/` par `tofu init`.

!!! note "Clé d'hôte SSH"
    La connexion SSH utilise `StrictHostKeyChecking=accept-new` (définie dans `mise.toml`) : elle accepte la clé d'une nouvelle VM (IAP authentifiant déjà l'instance) mais bloque une clé modifiée. Après une recréation de la VM, exécuter :
    ```bash
    mise run host:forget-key
    ```

### 3. Configuration de l'intérieur de la VM

```bash
mise run host:ansible
```

Pour relancer toute l'étape d'un bloc (OpenTofu, Ansible puis preuve) :

```bash
mise run host:up
```

## Cockpit

Cockpit sert à **observer** les VM, ouvrir leur **console** dans le navigateur, et les démarrer ou arrêter. Créer ou modifier une VM reste le travail du code (OpenTofu / Ansible), qui écraserait tout changement manuel.

Définir **une seule fois** un mot de passe pour le compte `debian` (Cockpit s'authentifie par mot de passe tandis que SSH reste en clé seule) :

```bash
mise run ssh sudo passwd debian
```

Puis, à chaque besoin, ouvrir le tunnel SSH par IAP :

```bash
mise run cockpit
```

La commande reste au premier plan tant que le tunnel est actif : ouvrir [https://localhost:9090](https://localhost:9090) (certificat auto-signé), puis fermer le tunnel avec `Ctrl-C`.

## Contrôles et preuves

Vérification en lecture seule (KVM présent, `virsh` sans `sudo`, image Debian de base présente, Cockpit en écoute sur `127.0.0.1` uniquement et répondant) :

```bash
mise run host:verify
```

Enregistrement de la sortie dans `report/preuves/host-verify.txt` (à committer pour le rapport) :

```bash
mise run host:proof
```

Connexion directe en SSH sur l'hôte :

```bash
mise run ssh
```

## Coût et cycle de vie

La VM est facturée tant qu'elle tourne ; le disque `pd-balanced` l'est en permanence ; Cloud NAT est facturé à l'heure et au volume sortant (notamment lors du téléchargement des images et des paquets, dont le bureau Ubuntu).

Arrêter la VM hors des sessions de travail :

```bash
mise run stop
```

La redémarrer avant de reprendre :

```bash
mise run start
```

## Secrets et état

- Aucun secret n'est versionné (voir `.gitignore`).
- L'état OpenTofu est stocké dans le bucket GCS privé et versionné `vinoveritas-1312-tofu-state` (un préfixe par étape).
- Les identifiants GCP proviennent localement de `gcloud auth application-default login`.
