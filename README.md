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
    tofu/       ressources GCP : réseau, adresse publique fixe, pare-feu, VM (OpenTofu, provider google)
    ansible/    configuration de l'intérieur de la VM : WireGuard, libvirt… (étape suivante)
```

Chaque étape de `infra/` sépare ce qu'OpenTofu crée (`tofu/`) de ce qu'Ansible configure (`ansible/`). À venir, au fil des étapes : les réseaux et VM du labo, puis le rapport.

## Architecture (étape 1)

```mermaid
flowchart LR
    mac["Mac<br/>tofu, gcloud"]

    subgraph gcp["GCP · projet vinoveritas-1312 · europe-west9"]
        subgraph vpc["VPC lab · sous-réseau host 10.10.0.0/24"]
            host["lab-host<br/>Debian 13, n2-highmem-8<br/>virtualisation imbriquée"]
        end
        iap["IAP<br/>35.235.240.0/20"]
        ip["adresse publique fixe<br/>lab-host-ip"]
        gcs["bucket GCS<br/>état OpenTofu"]
    end

    mac -- "SSH par IAP" --> iap -- "22/tcp" --> host
    ip --- host
    mac -- "tofu (état)" --> gcs
```

- **SSH seulement par IAP** : le port 22 n'est pas ouvert sur Internet. Le pare-feu du VPC refuse tout le reste en entrée.
- **Adresse publique fixe** : elle sera le point d'entrée WireGuard (étape suivante) et survit à une recréation de la VM.
- **Compte `debian`**, comme sur le serveur OVH, avec la clé SSH du Mac (métadonnées de la VM, OS Login désactivé).
- **Compte de service dédié** pour la VM, limité à l'écriture des journaux et des métriques.
- **Dimensionnement** : les VM du labo totalisent environ 26 Gio de RAM (SIEM01 8, DC01, FS01 et CLIENT01 4 chacune, pfSense et ADMIN01 2…). `n2-highmem-8` donne 8 vCPU et 64 Gio : de la marge pour l'hôte et les VM à venir (BACKUP01). La virtualisation imbriquée impose une série Intel (N1, N2, C2, C3, C4) : `variables.tf` le vérifie.
- **Disque de 250 Go** (`pd-balanced`) : il porte aussi le pool libvirt (images, ISO Windows, disques des VM). Recréer la VM efface tout le labo.

## Prérequis (Mac)

- [OpenTofu](https://opentofu.org) (version dans `.tool-versions`) et le [SDK gcloud](https://cloud.google.com/sdk/docs/install).
- Un compte Google avec les droits sur le projet (propriétaire, ou au moins administrateur Compute, IAM et Service Usage).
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

## Contrôles

Depuis `infra/1-host/tofu/` :

```bash
tofu output -raw ssh_command
```

Connexion à la VM par IAP. Pour vérifier que KVM est utilisable dans la VM (`vmx` présent, `/dev/kvm` existe) :

```bash
eval "$(tofu output -raw kvm_check_command)"
```

## Coût

La VM est facturée tant qu'elle tourne ; le disque et l'adresse fixe, tout le temps. L'arrêter quand on ne travaille pas :

```bash
gcloud compute instances stop lab-host --zone europe-west9-a
```

```bash
gcloud compute instances start lab-host --zone europe-west9-a
```

## Secrets

Rien de sensible n'est versionné (voir `.gitignore`). L'état OpenTofu est dans le bucket GCS (versionné, privé), plus sur le Mac. Les identifiants GCP sont ceux de `gcloud auth application-default login`.
