# Étape 1 — L'hôte cloud (GCP)

Cette étape crée la machine hôte (`lab-vm-host`) sur **Google Cloud** et la prépare pour héberger toutes les machines virtuelles de Vino Veritas.

Par sécurité, cette machine n'a **aucune adresse publique sur Internet** : on y accède uniquement à travers le sas authentifié de Google (IAP), et elle ne sort sur Internet que pour télécharger ses mises à jour et ses images système.

!!! abstract "En bref"
    - **Rôle** : hyperviseur de la maquette (héberge toutes les VM du labo, les images de base et l'interface Cockpit).
    - **Emplacement** : Google Cloud, projet `vinoveritas-1312`, zone `europe-west9-a`.
    - **Statut dans le rapport** : maquette pédagogique uniquement, non inventoriée comme actif de Vino Veritas ([Mission 2 — Choix de l'hôte](../rapport/mission-2.md#m2-hote)).
    - **Déployer** : `mise run up host` · **Démarrer / Arrêter** : `mise run start` / `mise run stop`

## Comment elle est isolée

```mermaid
flowchart LR
    mac["Poste Mac"]
    iap["IAP<br/>vérifie le compte Google"]
    net["Internet"]

    subgraph gcp["Google Cloud · réseau lab"]
        fw["Pare-feu VPC<br/>SSH depuis IAP seulement"]
        vm["lab-vm-host (Debian 13)<br/>KVM / libvirt · Cockpit"]
        nat["Cloud NAT"]
    end

    mac --> iap --> fw -- "SSH (22)" --> vm
    vm -- "sortie uniquement" --> nat --> net
```

## Premier lancement

À exécuter **une seule fois** avant le tout premier déploiement (OpenTofu ne peut pas créer lui-même son bucket d'état) :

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

## Déployer et utiliser

```bash
mise run up host       # Crée la VM hôte, installe KVM/images/Cockpit et enregistre la preuve
mise run ssh           # Ouvre une session SSH sur lab-vm-host (équivalent : mise run ssh host)
```

Pour lancer OpenTofu ou Ansible séparément, ou oublier la clé SSH après une recréation de la VM :

```bash
mise run apply host
mise run ansible host
mise run forget-key host
```

*(Committer le fichier `.terraform.lock.hcl` créé dans `infra/1-host/tofu/` après le premier `apply`.)*

### Observer les VM dans Cockpit

**Cockpit** sert à voir l'état des machines virtuelles, ouvrir leur console graphique dans le navigateur et les démarrer ou arrêter. Créer ou modifier une VM reste le rôle du code OpenTofu / Ansible.

Définir **une seule fois** un mot de passe local pour le compte `debian` (SSH reste par clé seule) :

```bash
mise run ssh host sudo passwd debian
```

Puis ouvrir le tunnel chiffré (rester sur le terminal tant que la session est ouverte ; `Ctrl-C` pour fermer) et visiter [https://localhost:9090](https://localhost:9090) *(certificat auto-signé)* :

```bash
mise run cockpit
```

### Arrêter la machine entre deux séances

La VM est facturée tant qu'elle tourne ; le disque l'est en permanence et Cloud NAT facture le volume sortant.

```bash
mise run stop    # Arrête lab-vm-host en fin de séance
mise run start   # Redémarre lab-vm-host avant de reprendre
```

#### Arrêt automatique en cas d'oubli { #arret-automatique }

Après **60 minutes sans aucune connexion SSH**, `lab-vm-host` arrête les VM du labo puis s'éteint. SSH est la seule porte d'entrée : terminal, Ansible, OpenTofu et tunnels web comptent tous comme une utilisation. Au prochain `mise run start`, les VM redémarrent avec l'hôte.

- Un terminal ou un tunnel **oublié mais ouvert** garde la machine allumée.
- Un traitement lancé **sans connexion SSH ouverte** serait interrompu. Pour laisser tourner le labo sans connexion (sauvegarde de nuit, par exemple) :

```bash
mise run idle:off   # Suspend l'arrêt automatique, jusqu'à idle:on ou au prochain démarrage
mise run idle:on    # Le rétablit, et le délai repart de zéro
```

### Ce qui est vérifié automatiquement

`mise run verify host` (et `mise run proof host`, enregistrée en [Annexe B](../rapport/annexe-b.md)) contrôle en lecture seule :

- la présence de la virtualisation matérielle KVM et l'accès à `virsh` sans `sudo` ;
- la présence des images cloud de base (**Debian 13** et **Ubuntu 26.04**) et de l'ISO de **Windows 11** ;
- l'écoute de Cockpit uniquement sur l'interface locale (`127.0.0.1:9090`) et sa réponse HTTP ;
- l'arrêt automatique (timer actif, dernier contrôle réussi), l'arrêt des VM avec l'hôte et la coupure des connexions SSH mortes.

---

## Sous le capot (détails techniques)

??? info "Ressources Google Cloud — OpenTofu (`infra/1-host/tofu/`)"
    - **Pas d'adresse publique** : sortie exclusivement via **Cloud NAT**, pare-feu VPC ouvert en entrée uniquement sur `22/tcp` depuis la plage **IAP** (`35.235.240.0/20`).
    - **Compte `debian`** : clé SSH du Mac injectée dans les métadonnées de l'instance (`ssh_public_key_path` personnalisable dans `terraform.tfvars`, OS Login désactivé).
    - **Compte de service dédié** : limité à l'écriture des journaux et métriques GCP.
    - **Dimensionnement (`n2-highmem-8`, 8 vCPU, 64 Gio de RAM)** : série Intel obligatoire pour la virtualisation imbriquée (validée dans `variables.tf`). Laisse de la marge pour l'ensemble du labo : `SIEM01` (8 Gio), `CLIENT01` (4 Gio, bureau Ubuntu), `SUPERVISION01` (4 Gio, Zabbix), `ADMIN01`/`DC01`/`FS01` (2 Gio chacun), `FW01`/`OVS` (1 Gio chacun) et `BACKUP01`.
    - **Disque système de 250 Go (`pd-balanced`)** : héberge aussi le pool libvirt (images de base et disques des VM). **Attention** : recréer `lab-vm-host` efface tout le labo.
    - **Fichiers** : `apis.tf` (activation des API Compute et IAP), `network.tf` (VPC, sous-réseau `10.10.0.0/24`, Cloud NAT, règle IAP), `host.tf` (VM et compte de service).
    - **État OpenTofu** : stocké dans le bucket GCS privé et versionné `vinoveritas-1312-tofu-state` (un préfixe par étape). Aucun secret n'est versionné dans Git.

??? info "Configuration de l'hyperviseur — Ansible (`infra/1-host/ansible/`)"
    Les rôles s'exécutent dans l'ordre (`cockpit` est partagé avec `FS01` dans `infra/ansible/roles/`) :

    ```mermaid
    flowchart LR
        libvirt["1. libvirt<br/>KVM, QEMU, UEFI, TPM"]
        images["2. images<br/>Debian 13, Ubuntu 26.04, ISO Windows 11"]
        cockpit["3. cockpit<br/>127.0.0.1:9090"]
        idle["4. idle_shutdown<br/>arrêt sans SSH"]
        verify["5. verify<br/>contrôles lecture seule"]

        libvirt --> images --> cockpit --> idle --> verify
    ```

    - **`libvirt`** : installe QEMU, libvirt, UEFI (`ovmf`), TPM 2.0 émulé (`swtpm-tools`, déverrouille le volume LUKS de `FS01`), `xorriso` et `nftables` (NAT du réseau `nat` à l'étape 2) ; ajoute `debian` aux groupes `libvirt` et `kvm`.
    - **`images`** : télécharge les images cloud et l'ISO de Windows 11 (étape 11) directement depuis l'hôte (sans passer par le tunnel IAP) dans `/var/lib/libvirt/images/base/` avec contrôle d'empreinte (SHA-512 pour Debian 13, SHA-256 pour Ubuntu 26.04 et Windows 11). Téléchargées une seule fois : les disques qcow2 des VM s'appuient dessus comme *backing file*.
    - **`cockpit`** : installé depuis les backports Debian sans paquets recommandés (évite NetworkManager), lié strictement à `127.0.0.1:9090`.
    - **`idle_shutdown`** : un timer systemd cherche toutes les 5 minutes une connexion SSH ouverte (`ss`) ou acceptée depuis le dernier contrôle (journal de `sshd`) ; après `idle_shutdown_minutes` (60) sans activité, il éteint l'hôte. CPU et réseau ne servent pas de critère : Zabbix et Wazuh ne sont jamais au repos. `libvirt-guests` arrête les VM avant l'hôte, et `sshd` coupe en 5 minutes environ les connexions mortes (Mac en veille).
    - **Clé SSH** : `infra/ssh_config` utilise `StrictHostKeyChecking accept-new` (accepte la clé d'une nouvelle VM tout en bloquant un changement inattendu).

??? note "Code source et correspondance dans le rapport"
    - Dossier IaC : `infra/1-host/` (`tofu/`, `ansible/host.yml`, rôles `libvirt`, `images` et `idle_shutdown`)
    - Rôle partagé : `infra/ansible/roles/cockpit/`
    - Rapport : [Mission 2 — Choix de l'hôte](../rapport/mission-2.md#m2-hote) · [Annexe A](../rapport/annexe-a.md) · [Annexe B](../rapport/annexe-b.md)
