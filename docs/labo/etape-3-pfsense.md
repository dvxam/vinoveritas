# Étape 3 — pfSense (`infra/3-pfsense`)

L'étape 3 prépare les supports d'installation sur l'hôte, crée la VM **pfSense CE 2.7.2** dans libvirt, puis la configure entièrement par Ansible (zones VLAN, DHCP, DNS, NAT sortant, journalisation vers `SIEM01` et matrice de flux).

## Architecture pfSense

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

Une fois pfSense opérationnel, les VM des étapes suivantes peuvent sortir par lui dès leur création (dans la limite des règles de filtrage), sans carte temporaire sur `nat`.

## Conception technique

### VM et supports d'installation

- **VM `pfsense`** (`infra/3-pfsense/tofu/`) : 2 vCPU, 2 Gio de RAM, disque vide de 16 Gio, cartes réseau `e1000` :
    - `em0` sur `nat` (WAN en DHCP, comme le réseau de l'école, MAC `02:50:00:00:00:00`) ;
    - `em1` sur `seg-trunk` (trunk 802.1Q vers OVS, MAC `02:50:00:00:00:01`).
    - **ACPI et APIC** activés explicitement : le provider libvirt ne les active pas par défaut et, sans eux, FreeBSD ne détecte aucune carte réseau sur une machine `q35`.
- **Supports** (rôle Ansible `media`, sur l'hôte dans `/var/lib/libvirt/images/media/`) :
    - ISO **pfSense CE 2.7.2** (dernière version CE publiée en ISO), téléchargée directement par l'hôte avec vérification SHA-256 puis décompressée ;
    - petit **ISO d'amorçage** (label `BOOTSTRAP`) construit avec `xorriso`, embarquant `bootstrap.sh` et un `config.xml` minimal.
    - Tant que le disque de la VM est vide, elle démarre automatiquement sur l'ISO d'installation.

### Configuration Ansible (`infra/3-pfsense/ansible/`)

- **Chemin d'accès** : l'hôte n'ayant aucune adresse dans le labo, Ansible passe par la VM OVS (`192.168.206.2`, port `mgmt` en VLAN 10) puis joint pfSense sur `10.50.10.1` (interface `ADMIN`, conformément au flux **F13**), avec le compte `admin` et le Python intégré de pfSense (`/usr/local/bin/python3.11`).
- **Collection `pfsensible.core`** : installée automatiquement par `mise` dans `infra/3-pfsense/ansible/collections/` (ignoré par Git).
- **Éléments configurés** par le rôle `pfsense` (données dans `ansible/group_vars/all.yml` et `ansible/host_vars/pfsense.yml`) :
    - nom d'hôte, fuseau horaire et WAN (`em0`, MTU `1460`) ;
    - VLAN `20`, `30`, `40` et interfaces `SERVEURS`, `POSTES`, `SAUVEGARDE` (`ADMIN` en VLAN 10 étant déjà posé par l'amorçage) ;
    - **DHCP** sur `POSTES` (`10.50.30.100` à `.199`, serveur DNS = `DC01` `10.50.20.10`) ;
    - **résolveur DNS** sur `ADMIN`, `SERVEURS` et `SAUVEGARDE` ;
    - **NAT sortant** automatique couvrant les quatre zones ;
    - envoi des **journaux** vers `SIEM01` (`10.50.20.30`) ;
    - alias et règles correspondant aux flux autorisés de la mission 2 (**F21** et **F22** désactivées) ;
    - suppression des règles « *allow all* » d'usine (la règle anti-blocage reste active).

## Déploiement et installation à la console

### 1. Préparer les ISO et créer la VM

```bash
# Télécharge l'ISO pfSense (~400 Mo au premier lancement) et génère l'ISO BOOTSTRAP
mise run pfsense:media

# Crée la VM pfSense dans libvirt
mise run pfsense:apply
```

Committer le fichier `.terraform.lock.hcl` de `infra/3-pfsense/tofu/` s'il a changé.

### 2. Installer pfSense via la console Cockpit

Ouvrir Cockpit (`mise run cockpit`, puis [https://localhost:9090](https://localhost:9090) → *Machines* → `pfsense` → *Console*) :

1. Accepter la licence, choisir **Install**, conserver le clavier par défaut.
2. Choisir le partitionnement **Auto (UFS)** sur le disque `ada0` de 16 Gio (ne pas choisir ZFS, déconseillé sous 8 Gio de RAM), disque entier, puis valider.
3. En fin d'installation, quand l'installeur propose d'ouvrir un shell (*Shell*, ou *Yes* à « *open a shell… manual modifications* »), accepter et exécuter :

```sh
mkdir /tmp/b; mount_cd9660 /dev/iso9660/BOOTSTRAP /tmp/b; sh /tmp/b/bootstrap.sh
```

`bootstrap.sh` écrit directement un `/cf/conf/config.xml` minimal (WAN `em0` en DHCP avec MTU 1460, VLAN 10 sur `em1`, interface `ADMIN` `em1.10` en `10.50.10.1/24` sans DHCP, SSH par clé seule avec la clé du Mac) et désactive l'assistant initial.

4. Taper `exit`, puis choisir **Reboot**. Au démarrage, pfSense affiche son menu avec le WAN en `192.168.206.x` et `ADMIN` en `10.50.10.1`.

!!! tip "Si l'installeur ne propose pas de shell"
    Laisser la VM redémarrer, choisir `8) Shell` dans le menu de la console (si pfSense demande d'abord d'affecter les interfaces : pas de VLAN, WAN `em0`, LAN `em1`), taper la même commande `mount_cd9660 … && sh /tmp/b/bootstrap.sh`, puis `reboot`.

### 3. Configurer pfSense par Ansible

```bash
mise run pfsense:ansible
```

Cette tâche installe la collection `pfsensible.core` puis attend jusqu'à une heure que pfSense réponde en SSH : elle peut donc être lancée dès la fin de `pfsense:apply`, pendant l'installation à la console.

Accès SSH direct au menu de la console pfSense (rebond hôte + OVS) :

```bash
mise run pfsense:ssh
```

En cas de recréation de la VM pfSense, purger l'ancienne clé d'hôte :

```bash
mise run pfsense:forget-key
```

### Enchaîner tout le labo

Pour relancer toutes les étapes dans l'ordre (`host:up`, `network:up`, `pfsense:up`) en s'arrêtant à la première erreur :

```bash
mise run lab:up
```

Chaque `tofu apply` affiche son plan et attend `yes` avant d'appliquer, ce qui offre un point de contrôle systématique.

## Contrôles et preuves

Les contrôles en lecture seule vérifient :

- **sur l'hôte** : présence des deux ISO, dont l'ISO d'amorçage avec le label `BOOTSTRAP` ;
- **dans pfSense** : adresse WAN dans `nat` et MTU `1460`, route par défaut par l'hôte, passerelle de chaque zone sur son VLAN, DHCP (`POSTES`, DNS = `DC01`) et résolveur DNS actifs, chargement de toutes les règles actives de la matrice (sans F21, F22 ni règles « *allow all* »), NAT sortant sur les quatre zones, SSH par clé seule et envoi des journaux vers `SIEM01`.

```bash
# Contrôles seuls
mise run pfsense:verify

# Contrôles + enregistrement dans report/preuves/pfsense-verify.txt
mise run pfsense:proof
```

## Secrets

Le mot de passe de l'interface web pfSense est généré aléatoirement au premier lancement de `pfsense:ansible` dans `infra/3-pfsense/ansible/secrets/pfsense-admin-password` (ignoré par Git). Python 3.13 ne disposant pas de hachage bcrypt en bibliothèque standard, le hash est calculé directement par le PHP de pfSense.
