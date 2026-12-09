# vinoveritas

Le TP « Sécurisation d'une infrastructure Windows » (IRIS) au complet : le rapport et le labo qui le met en œuvre, dans un seul dépôt.

Il remplace deux dépôts, repris ici étape par étape :

- `vinoveritas-book` : le rapport (brouillons, LaTeX, Typst) ;
- `vinoveritas-lab` : le labo (OpenTofu, Ansible), qui tournait sur un serveur dédié OVH.

Le labo tourne maintenant sur **Google Cloud** (projet `vinoveritas-1312`) : une VM Debian 13 avec la virtualisation imbriquée, qui fait tourner KVM/libvirt comme le serveur OVH le faisait.

## Structure

```
infra/
  1-host/       VM hôte du labo sur GCP
    tofu/       ressources GCP : réseau, Cloud NAT, pare-feu, VM (OpenTofu, provider google)
    ansible/    configuration de l'intérieur de la VM : libvirt, Cockpit (Ansible)
```

Chaque étape de `infra/` sépare ce qu'OpenTofu crée (`tofu/`) de ce qu'Ansible configure (`ansible/`). À venir, au fil des étapes : les réseaux et VM du labo, puis le rapport.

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
- **KVM/libvirt** (rôle `libvirt`) : QEMU, libvirt, UEFI (`ovmf`), TPM 2.0 émulé (`swtpm-tools`, pour Windows 11), `xorriso` pour les ISO d'installation. Le compte `debian` pilote libvirt sans `sudo` (groupes `libvirt` et `kvm`).
- **Cockpit** (rôle `cockpit`) pour voir les VM, ouvrir leur console dans le navigateur, les démarrer et les arrêter. Il n'écoute que sur `127.0.0.1` : on l'atteint par un tunnel SSH, donc par IAP. Paquets des backports, comme Cockpit le conseille pour Debian, sans les recommandations (le paquet `cockpit` complet installerait NetworkManager).
- **Disque de 250 Go** (`pd-balanced`) : il porte aussi le pool libvirt (images, ISO Windows, disques des VM). Recréer la VM efface tout le labo.

## Prérequis (Mac)

- [OpenTofu](https://opentofu.org) (version dans `.tool-versions`) et le [SDK gcloud](https://cloud.google.com/sdk/docs/install).
- Un compte Google avec les droits sur le projet (propriétaire, ou au moins administrateur Compute, IAM et Service Usage, et utilisateur de tunnel IAP).
- [Ansible](https://docs.ansible.com) (`ansible-core` suffit : seuls les modules intégrés servent).
- Une clé SSH `~/.ssh/id_ed25519.pub` (autre chemin : `ssh_public_key_path` dans `terraform.tfvars`).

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
cd infra/1-host/tofu && tofu init && tofu apply
```

Committer ensuite le fichier `.terraform.lock.hcl` créé par `tofu init`.

Enfin, pour un `ssh lab-vm-host` ordinaire (dont se serviront libvirt et Ansible), ajouter à `~/.ssh/config` le bloc donné par :

```bash
tofu output -raw ssh_config
```

Puis l'intérieur de la VM (l'inventaire passe lui-même par IAP, sans dépendre de `~/.ssh/config`) :

```bash
cd infra/1-host/ansible && ansible-playbook host.yml
```

## Cockpit

Une seule fois, un mot de passe pour le compte `debian` (Cockpit ne se connecte que par mot de passe ; SSH reste en clé seule) :

```bash
ssh -t lab-vm-host sudo passwd debian
```

Puis, à chaque fois, le tunnel :

```bash
ssh -N -L 9090:127.0.0.1:9090 lab-vm-host
```

et https://localhost:9090 (certificat auto-signé). Cockpit sert à regarder, ouvrir les consoles, démarrer et arrêter les VM ; les créer ou les modifier reste le travail du code (étapes suivantes), qui défairait des changements faits à la main.

## Contrôles

Depuis `infra/1-host/tofu/`. Connexion :

```bash
ssh lab-vm-host
```

Sans le bloc dans `~/.ssh/config` : `tofu output -raw ssh_command`.

Pour vérifier que KVM est utilisable dans la VM (`vmx` présent, `/dev/kvm` existe) :

```bash
eval "$(tofu output -raw kvm_check_command)"
```

Depuis `infra/1-host/ansible/`, les contrôles en lecture seule de libvirt (KVM présent, `virsh` sans `sudo`) et de Cockpit (écoute sur `127.0.0.1` seulement, répond) :

```bash
ansible-playbook host.yml --tags verify
```

## Coût

La VM est facturée tant qu'elle tourne ; le disque, tout le temps ; Cloud NAT, à l'heure et au volume sortant (téléchargement des ISO Windows). L'arrêter quand on ne travaille pas :

```bash
gcloud compute instances stop lab-vm-host --zone europe-west9-a
```

```bash
gcloud compute instances start lab-vm-host --zone europe-west9-a
```

## Secrets

Rien de sensible n'est versionné (voir `.gitignore`). L'état OpenTofu est dans le bucket GCS (versionné, privé), plus sur le Mac. Les identifiants GCP sont ceux de `gcloud auth application-default login`.
