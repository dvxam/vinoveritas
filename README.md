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
    tofu/       ressources GCP : réseau, Cloud NAT, pare-feu, VM, accès Tailscale (OpenTofu, provider google)
    ansible/    configuration de l'intérieur de la VM : libvirt… (étape suivante)
```

Chaque étape de `infra/` sépare ce qu'OpenTofu crée (`tofu/`) de ce qu'Ansible configure (`ansible/`). À venir, au fil des étapes : les réseaux et VM du labo, puis le rapport.

## Architecture (étape 1)

```mermaid
flowchart LR
    mac["Mac<br/>tofu, gcloud, Tailscale"]
    ts["Tailscale<br/>(coordination, relais)"]

    subgraph gcp["GCP · projet vinoveritas-1312 · europe-west9"]
        subgraph vpc["VPC lab · sous-réseau host 10.10.0.0/24"]
            host["lab-host<br/>Debian 13, n2-highmem-8<br/>virtualisation imbriquée"]
        end
        nat["Cloud NAT<br/>sortie Internet"]
        iap["IAP<br/>35.235.240.0/20"]
        sm["Secret Manager<br/>clé Tailscale"]
        gcs["bucket GCS<br/>état OpenTofu"]
    end

    mac -- "SSH par le tailnet" --> host
    host -- "sortant seulement" --> nat --> ts
    mac --> ts
    mac -. "SSH par IAP (secours)" .-> iap -. "22/tcp" .-> host
    host -- "clé au démarrage" --> sm
    mac -- "tofu (état)" --> gcs
```

- **Pas d'adresse publique** : la VM sort sur Internet par Cloud NAT et n'est joignable par aucun port depuis Internet. Le pare-feu du VPC refuse tout en entrée, sauf SSH depuis IAP.
- **Accès par Tailscale** (remplace le tunnel WireGuard du serveur OVH) : la VM rejoint le tailnet à son premier démarrage (script `scripts/startup.sh.tftpl`), sous le nom `lab-host` et le tag `tag:lab-host`. Tailscale n'ouvre aucun port : il ne fait que des connexions sortantes. Une VM recréée revient seule dans le tailnet.
- **Clé Tailscale dans Secret Manager**, créée à la main : elle n'est ni dans le code ni dans l'état OpenTofu. Seul le compte de service de la VM peut la lire.
- **SSH par IAP en secours**, si Tailscale ne marche pas (premier démarrage raté, clé expirée).
- **Compte `debian`**, comme sur le serveur OVH, avec la clé SSH du Mac (métadonnées de la VM, OS Login désactivé).
- **Compte de service dédié** pour la VM, limité à l'écriture des journaux et des métriques.
- **Dimensionnement** : les VM du labo totalisent environ 26 Gio de RAM (SIEM01 8, DC01, FS01 et CLIENT01 4 chacune, pfSense et ADMIN01 2…). `n2-highmem-8` donne 8 vCPU et 64 Gio : de la marge pour l'hôte et les VM à venir (BACKUP01). La virtualisation imbriquée impose une série Intel (N1, N2, C2, C3, C4) : `variables.tf` le vérifie.
- **Disque de 250 Go** (`pd-balanced`) : il porte aussi le pool libvirt (images, ISO Windows, disques des VM). Recréer la VM efface tout le labo.

## Prérequis (Mac)

- [OpenTofu](https://opentofu.org) (version dans `.tool-versions`) et le [SDK gcloud](https://cloud.google.com/sdk/docs/install).
- Un compte Google avec les droits sur le projet (propriétaire, ou au moins administrateur Compute, IAM et Service Usage).
- Une clé SSH `~/.ssh/id_ed25519.pub` (autre chemin : `ssh_public_key_path` dans `terraform.tfvars`).
- [Tailscale](https://tailscale.com/download) sur le Mac, connecté au tailnet, avec MagicDNS (actif par défaut).

## Premier lancement

Une seule fois : connexion, bucket de l'état OpenTofu (un `backend` ne peut pas le créer lui-même), puis clé Tailscale.

### GCP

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

### Tailscale

1. Dans la [politique du tailnet](https://login.tailscale.com/admin/acls), déclarer le tag de la VM :

   ```json
   "tagOwners": {
     "tag:lab-host": ["autogroup:admin"]
   }
   ```

2. Créer une clé d'authentification dans la [console d'administration](https://login.tailscale.com/admin/settings/keys) : **réutilisable**, **taguée `tag:lab-host`**, non éphémère. Réutilisable pour qu'une VM recréée puisse rejoindre le tailnet avec la même clé. Elle expire au plus tard après 90 jours : la remplacer dans Secret Manager avant de recréer la VM. Un nœud tagué, lui, n'expire pas.

3. La ranger dans Secret Manager, sans qu'elle passe dans l'historique du shell :

   ```bash
   gcloud services enable secretmanager.googleapis.com
   ```

   ```bash
   read -rs TS_KEY && printf '%s' "$TS_KEY" | gcloud secrets create tailscale-auth-key --replication-policy=user-managed --locations=europe-west9 --data-file=- && unset TS_KEY
   ```

   Pour la remplacer plus tard : même commande avec `gcloud secrets versions add tailscale-auth-key --data-file=-`.

### La VM

```bash
cd infra/1-host/tofu && tofu init && tofu apply
```

Committer ensuite le fichier `.terraform.lock.hcl` créé par `tofu init`.

## Contrôles

Depuis `infra/1-host/tofu/`. Une minute ou deux après l'`apply`, `lab-host` apparaît dans le tailnet (`tailscale status` sur le Mac). Connexion :

```bash
ssh debian@lab-host
```

Si elle n'apparaît pas, le journal du script de démarrage, par IAP :

```bash
eval "$(tofu output -raw startup_log_command)"
```

Connexion de secours par IAP : `tofu output -raw ssh_iap_command`.

Pour vérifier que KVM est utilisable dans la VM (`vmx` présent, `/dev/kvm` existe) :

```bash
eval "$(tofu output -raw kvm_check_command)"
```

## Coût

La VM est facturée tant qu'elle tourne ; le disque, tout le temps ; Cloud NAT, à l'heure et au volume sortant (téléchargement des ISO Windows). L'arrêter quand on ne travaille pas :

```bash
gcloud compute instances stop lab-host --zone europe-west9-a
```

```bash
gcloud compute instances start lab-host --zone europe-west9-a
```

Arrêtée, la VM reste dans le tailnet (hors ligne) et le rejoint au redémarrage. Recréée, elle s'inscrit comme un nouveau nœud : supprimer l'ancien `lab-host` dans la console Tailscale, sinon le nouveau prend le nom `lab-host-1`.

## Secrets

Rien de sensible n'est versionné (voir `.gitignore`). L'état OpenTofu est dans le bucket GCS (versionné, privé), plus sur le Mac. Les identifiants GCP sont ceux de `gcloud auth application-default login`. La clé Tailscale est dans Secret Manager (`tailscale-auth-key`), lisible par le compte de service de la VM seulement.
