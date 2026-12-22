# Architecture globale

Le labo reproduit l'infrastructure cible de **Vino Veritas** à l'intérieur d'une VM Google Cloud faisant office d'hyperviseur KVM/libvirt par virtualisation imbriquée.

!!! note "Équivalence VMware / KVM"
    Le sujet du TP évoque VMware et ses *LAN Segments*. Sur KVM/libvirt, l'équivalent exact est obtenu par des réseaux isolés sans adresse sur l'hôte (un segment par VM) raccordés à un commutateur virtuel **Open vSwitch**. L'hôte KVM est uniquement la maquette du TP et n'est pas inventorié comme actif de l'entreprise ; Open vSwitch, lui, représente un commutateur réel et reste un actif.

## Vue d'ensemble des accès et couches

```mermaid
flowchart LR
    mac["Mac<br/>mise, tofu, ansible, gcloud, ssh"]

    subgraph gcp["GCP · projet vinoveritas-1312 · europe-west9"]
        iap["IAP<br/>35.235.240.0/20"]
        nat_gcp["Cloud NAT<br/>sortie Internet"]
        gcs["Bucket GCS<br/>état OpenTofu"]

        subgraph host["lab-vm-host · Debian 13 · KVM/libvirt (10.10.0.0/24)"]
            net_nat["réseau nat<br/>192.168.206.0/24"]
            fw["FW01 (Debian 13, nftables)<br/>wan · trunk"]
            ovs["VM OVS (Debian 13)<br/>pont br0 · mgmt 10.50.10.2"]
            vlans["VLAN 10 ADMIN · VLAN 20 SERVEURS<br/>VLAN 30 POSTES · VLAN 40 SAUVEGARDE"]
        end
    end

    mac -- "SSH par IAP (22/tcp)" --> iap --> host
    mac -- "État OpenTofu" --> gcs
    host -- "Sortant uniquement" --> nat_gcp
    fw -- "WAN (NAT)" --- net_nat
    fw == "seg-trunk 802.1Q" === ovs
    ovs -- "Ports d'accès" --- vlans
```

## Plan d'adressage

### Plages réservées (sans chevauchement)

| Plage | Rôle |
|---|---|
| `10.10.0.0/24` | Sous-réseau GCP de la VM hôte (`lab-vm-host`) |
| `192.168.206.0/24` | Réseau libvirt `nat` (simule le réseau de l'école, passerelle hôte `.1`, DHCP `.100`–`.199`, MTU `1460`) |
| `10.50.0.0/16` | Réseau interne du labo Vino Veritas (`vinoveritas.local`) |

### Zones et VLAN du labo

| VLAN | Zone | Réseau | Passerelle (FW01) | Services / Machines |
|---:|---|---|---|---|
| **10** | `ADMIN` | `10.50.10.0/24` | `10.50.10.1` | `FW01` (`.1`), `OVS mgmt` (`.2`), `ADMIN01` (`.10`, Debian 13) |
| **20** | `SERVEURS` | `10.50.20.0/24` | `10.50.20.1` | `DC01` (`.10`, Debian 13 / Samba AD), `FS01` (`.20`, Debian 13 / Samba), `SIEM01` (`.30`, Debian 13 / Wazuh), `SUPERVISION01` (`.40`, Debian 13 / Zabbix) |
| **30** | `POSTES` | `10.50.30.0/24` | `10.50.30.1` | `CLIENT01` (Ubuntu Desktop 26.04) — DHCP `.100` à `.199` (réservation `.100` pour CLIENT01), DNS = `DC01` |
| **40** | `SAUVEGARDE` | `10.50.40.0/24` | `10.50.40.1` | `BACKUP01` (`.10`, Debian 13) |

Ces valeurs sont décrites une seule fois pour Ansible dans `infra/ansible/group_vars/all.yml`, avec les comptes du domaine (`ad_users`) et la matrice des partages (`shares`).

!!! tip "Principe OS retenu"
    **Debian 13** partout, sauf **CLIENT01** (Ubuntu Desktop). Le sujet prévoit pfSense, Windows Server 2022 (`DC01`, `FS01`) et Windows 11 (`CLIENT01`) : l'auteur les a remplacés par FW01 (nftables), Samba AD, Samba et Ubuntu, écart expliqué dans le rapport. L'administration se fait en SSH depuis `ADMIN01` (`samba-tool` sur `DC01` pour l'annuaire).

## Architecture par étape

### Étape 1 — Hôte GCP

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

- **Aucune adresse publique** ni port exposé sur Internet ; la sortie passe exclusivement par **Cloud NAT**.
- **SSH uniquement par IAP** (`35.235.240.0/20`), remplaçant le tunnel WireGuard de l'ancien serveur OVH. Tous les flux d'administration (OpenTofu libvirt, Ansible, Cockpit, consoles des VM) transitent par ce tunnel.

### Étape 2 — Réseaux libvirt et Open vSwitch

```mermaid
flowchart TB
    mac["Mac<br/>tofu, ansible"]

    subgraph host["lab-vm-host · KVM/libvirt"]
        nat["réseau nat 192.168.206.0/24<br/>(le réseau de l'école : NAT vers Internet)"]
        ovs["VM OVS (Debian 13)<br/>pont br0, mgmt 10.50.10.2 (VLAN 10)"]
        trunk["seg-trunk<br/>(vers FW01, étape suivante)"]
        segs["seg-admin · seg-dc · seg-fs · seg-siem<br/>seg-supervision · seg-cli · seg-backup"]
    end

    mac -- "IAP, puis SSH (ProxyCommand)" --> host
    ovs -- "192.168.206.2 (temporaire)" --- nat
    ovs == "trunk 802.1Q" === trunk
    ovs -- "ports d'accès<br/>VLAN 10, 20, 30, 40" --- segs
```

- Chaque machine dispose de son propre segment isolé (`seg-admin`, `seg-dc`, `seg-fs`, `seg-siem`, `seg-supervision`, `seg-cli`, `seg-backup`), raccordé à un port d'accès du pont `br0` dans la VM OVS.
- `seg-trunk` transporte les trames étiquetées 802.1Q entre OVS et FW01 sans filtrage VLAN au niveau du pont de l'hôte.

### Étape 3 — Pare-feu et routeur FW01

```mermaid
flowchart LR
    mac["Mac<br/>tofu, ansible"]

    subgraph host["lab-vm-host · KVM/libvirt"]
        nat["réseau nat<br/>(l'école)"]
        fw["FW01 (Debian 13)<br/>wan (DHCP)<br/>trunk : admin, serveurs, postes, sauvegarde"]
        ovs["VM OVS<br/>mgmt 10.50.10.2"]
    end

    mac -- "IAP, hôte, puis OVS (ProxyCommand)" --> ovs
    ovs -- "VLAN 10 : SSH 10.50.10.1" --> fw
    fw -- "WAN, NAT sortant" --- nat
    fw == "seg-trunk 802.1Q" === ovs
```

- cloud-init pose tout le réseau de FW01 (cartes `wan` et `trunk`, une interface VLAN par zone) ; Ansible configure nftables, Kea (DHCP), Unbound (DNS), chrony (NTP) et rsyslog.
- L'hôte n'a aucune adresse dans le labo : Ansible rebondit sur la VM OVS (`192.168.206.2`), dont le port `mgmt` est en VLAN 10, pour atteindre FW01 en `10.50.10.1` conformément au flux **F13**.
- Une fois FW01 en place, les VM des étapes suivantes sortent par lui dès leur création (dans la limite des règles), sans lien temporaire sur `nat`.

### Étapes 4 à 7 — Machines des zones

```mermaid
flowchart LR
    ovs["VM OVS<br/>mgmt 10.50.10.2"]
    fw["FW01"]
    admin["ADMIN01 · 10.50.10.10<br/>Debian 13"]
    dc["DC01 · 10.50.20.10<br/>Samba AD DC"]
    fs["FS01 · 10.50.20.20<br/>Samba, membre du domaine"]
    cli["CLIENT01 · 10.50.30.100<br/>Ubuntu Desktop, SSSD"]

    ovs -- "VLAN 10 (F14)" --- admin
    ovs -- "SSH à travers FW01 (F11)" --> fw
    fw --> dc
    fw --> fs
    fw -. "F21 temporaire" .-> cli
```

| Étape | Dossier | Machine | Rôle |
|---|---|---|---|
| 4 | `infra/4-admin` | ADMIN01 | Poste d'administration dédié, hors domaine |
| 5 | `infra/5-dc` | DC01 | Samba AD DC : annuaire, Kerberos, DNS, comptes et groupes |
| 6 | `infra/6-files` | FS01 | Serveur de fichiers Samba : partages par service, ACL, SMB 3 chiffré, audit |
| 7 | `infra/7-client` | CLIENT01 | Poste Ubuntu Desktop joint au domaine, configuré pendant l'ouverture de F21 |

Toutes les VM sont créées par le module `infra/modules/debian_vm` (cloud-init : nom, compte, clé SSH, réseau, éventuellement VLAN). Les serveurs Debian partagent le rôle Ansible `debian_base` (`infra/ansible/roles/`).

## Chaîne de connexion SSH

La connexion SSH par IAP n'est décrite qu'à un seul endroit : `[vars] ssh_args` dans `mise.toml` (avec `CLOUDSDK_CORE_PROJECT` et `CLOUDSDK_COMPUTE_ZONE` dans `[env]`). Aucune entrée dans `~/.ssh/config` n'est requise :

- **OpenTofu** pilote libvirt via `qemu+sshcmd://lab-vm-host/system` en invoquant `infra/bin/lab-ssh`, qui réutilise ces options.
- **Ansible** et les tâches `mise` (`ssh`, `cockpit`, `network:ssh`, `firewall:ssh`, `admin:ssh`, `dc:ssh`, `files:ssh`, `client:ssh`, `supervision:ssh`, `siem:ssh`) s'appuient sur la même configuration, en rebondissant par IAP → `lab-vm-host` → `OVS`, puis vers la machine (à travers FW01 pour les autres zones).
- `StrictHostKeyChecking=accept-new` accepte automatiquement la clé d'une nouvelle VM (IAP authentifiant déjà l'instance) tout en bloquant tout changement inattendu de clé.
