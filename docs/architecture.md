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
            pf["pfSense CE 2.7.2<br/>WAN em0 · Trunk em1"]
            ovs["VM OVS (Debian 13)<br/>pont br0 · mgmt 10.50.10.2"]
            vlans["VLAN 10 ADMIN · VLAN 20 SERVEURS<br/>VLAN 30 POSTES · VLAN 40 SAUVEGARDE"]
        end
    end

    mac -- "SSH par IAP (22/tcp)" --> iap --> host
    mac -- "État OpenTofu" --> gcs
    host -- "Sortant uniquement" --> nat_gcp
    pf -- "WAN (NAT)" --- net_nat
    pf == "seg-trunk 802.1Q" === ovs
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

| VLAN | Zone | Réseau | Passerelle (pfSense) | Services / Machines |
|---:|---|---|---|---|
| **10** | `ADMIN` | `10.50.10.0/24` | `10.50.10.1` | `pfSense` (`.1`), `OVS mgmt` (`.2`), `ADMIN01` (`.10`, Debian 13) |
| **20** | `SERVEURS` | `10.50.20.0/24` | `10.50.20.1` | `DC01` (`.10`, Windows Server 2022), `FS01` (`.20`, Windows Server 2022), `SIEM01` (`.30`, Debian 13 / Wazuh) |
| **30** | `POSTES` | `10.50.30.0/24` | `10.50.30.1` | `CLIENT01` (Windows 11) — DHCP `.100` à `.199`, DNS = `DC01` |
| **40** | `SAUVEGARDE` | `10.50.40.0/24` | `10.50.40.1` | `BACKUP01` (`.10`, Debian 13) |

!!! tip "Principe OS retenu"
    **Debian 13** hors domaine est utilisé partout où le sujet n'impose pas Windows (`ADMIN01`, `BACKUP01`, `SIEM01`, `OVS`). Les consoles AD et GPO s'utilisent en RDP sur `DC01` depuis `ADMIN01`.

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
        trunk["seg-trunk<br/>(vers pfSense, étape suivante)"]
        segs["seg-admin · seg-dc · seg-fs · seg-siem<br/>seg-cli · seg-backup"]
    end

    mac -- "IAP, puis SSH (ProxyCommand)" --> host
    ovs -- "192.168.206.2 (temporaire)" --- nat
    ovs == "trunk 802.1Q" === trunk
    ovs -- "ports d'accès<br/>VLAN 10, 20, 30, 40" --- segs
```

- Chaque machine dispose de son propre segment isolé (`seg-admin`, `seg-dc`, `seg-fs`, `seg-siem`, `seg-cli`, `seg-backup`), raccordé à un port d'accès du pont `br0` dans la VM OVS.
- `seg-trunk` transporte les trames étiquetées 802.1Q entre OVS et pfSense sans filtrage VLAN au niveau du pont de l'hôte.

### Étape 3 — Pare-feu et routeur pfSense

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

- L'hôte n'a aucune adresse dans le labo : Ansible rebondit sur la VM OVS (`192.168.206.2`), dont le port `mgmt` est en VLAN 10, pour atteindre pfSense en `10.50.10.1` conformément au flux **F13**.
- Une fois pfSense en place, les VM des étapes suivantes peuvent sortir par lui dès leur création (dans la limite des règles), sans lien temporaire sur `nat`.

## Chaîne de connexion SSH

La connexion SSH par IAP n'est décrite qu'à un seul endroit : `[vars] ssh_args` dans `mise.toml` (avec `CLOUDSDK_CORE_PROJECT` et `CLOUDSDK_COMPUTE_ZONE` dans `[env]`). Aucune entrée dans `~/.ssh/config` n'est requise :

- **OpenTofu** pilote libvirt via `qemu+sshcmd://lab-vm-host/system` en invoquant `infra/bin/lab-ssh`, qui réutilise ces options.
- **Ansible** et les tâches `mise` (`ssh`, `cockpit`, `network:ssh`, `pfsense:ssh`) s'appuient sur la même configuration, en rebondissant successivement par IAP → `lab-vm-host` → `OVS` → `pfSense`.
- `StrictHostKeyChecking=accept-new` accepte automatiquement la clé d'une nouvelle VM (IAP authentifiant déjà l'instance) tout en bloquant tout changement inattendu de clé.
