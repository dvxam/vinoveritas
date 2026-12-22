# Étape 2 — Réseaux et Open vSwitch (`infra/2-network`)

L'étape 2 crée les réseaux libvirt (le réseau `nat` et les segments isolés), le pool de disques `lab` et la VM **Open vSwitch** qui assure la commutation VLAN 802.1Q du labo.

## Architecture réseau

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

## Conception technique

### Ressources libvirt (`infra/2-network/tofu/`)

- **Réseau `nat`** (`192.168.206.0/24`, hôte en `.1`, DHCP `.100`–`.199`, MTU `1460` alignée sur le réseau GCP) : représente le réseau de l'école du sujet. libvirt le traduit derrière l'adresse de l'hôte via `nftables`, qui sort par Cloud NAT.
- **Segments isolés** (`seg-admin`, `seg-dc`, `seg-fs`, `seg-siem`, `seg-supervision`, `seg-cli`, `seg-backup`, plus `seg-trunk` vers FW01) : ponts sans adresse sur l'hôte, sans DHCP ni routage — l'équivalent des *LAN Segments* VMware. Le pont hôte ne filtre pas les étiquettes VLAN, ce qui laisse `seg-trunk` transporter les trames 802.1Q.
- **Pool `lab`** (`/var/lib/libvirt/images/lab`) : héberge les disques des VM du labo.
- **VM OVS** (module partagé `infra/modules/debian_vm`, 1 vCPU, 1 Gio de RAM, disque de 8 Gio) : compte `debian` avec la clé SSH du Mac, une carte par segment aux adresses MAC fixes et une carte temporaire sur `nat` en `192.168.206.2` pour l'administration initiale par Ansible et le téléchargement des paquets.

### Affectation des ports Open vSwitch (`infra/2-network/ansible/`)

| Interface (`.link`) | Adresse MAC | Mode / VLAN | Destination |
|---|---|---|---|
| `seg-trunk` | `02:50:00:00:01:01` | Trunk 802.1Q | `FW01` (carte `trunk`) |
| `seg-admin` | `02:50:00:00:01:10` | Accès — VLAN 10 | `ADMIN01` |
| `seg-dc` | `02:50:00:00:01:20` | Accès — VLAN 20 | `DC01` |
| `seg-fs` | `02:50:00:00:01:21` | Accès — VLAN 20 | `FS01` |
| `seg-siem` | `02:50:00:00:01:22` | Accès — VLAN 20 | `SIEM01` |
| `seg-supervision` | `02:50:00:00:01:23` | Accès — VLAN 20 | `SUPERVISION01` |
| `seg-cli` | `02:50:00:00:01:30` | Accès — VLAN 30 | `CLIENT01` |
| `seg-backup` | `02:50:00:00:01:40` | Accès — VLAN 40 | `BACKUP01` |
| `mgmt` (port interne `br0`) | — | Accès — VLAN 10 | Administration OVS (`10.50.10.2/24`, passerelle `10.50.10.1`, flux F14) |

Le rôle Ansible `ovs` :

1. renomme chaque carte du nom de son segment via des fichiers systemd `.link` basés sur l'adresse MAC (appliqués lors d'un redémarrage automatique de la VM) ;
2. configure le pont `br0` et ses ports directement par `ovs-vsctl` (la collection `openvswitch.openvswitch` n'étant plus maintenue) ;
3. crée le port interne `mgmt` en VLAN 10 (`10.50.10.2/24`) avec une route vers `10.50.0.0/16` via FW01 (`10.50.10.1`).

!!! warning "Double définition à maintenir synchronisée"
    Les segments et les adresses MAC de la VM OVS sont définis à deux endroits : `infra/2-network/tofu/network.tf` (réseaux et cartes) et `infra/2-network/ansible/host_vars/ovs.yml` (ports et VLAN). Toute modification doit être reportée dans les deux fichiers.

## Accès

- **OpenTofu** pilote libvirt à distance via `qemu+sshcmd://lab-vm-host/system`, en invoquant `infra/bin/lab-ssh` (qui reprend les options IAP de `mise.toml`).
- **Ansible** joint la VM OVS en rebondissant sur l'hôte (`ProxyCommand`).
- Pour ouvrir un shell interactif sur la VM OVS :

```bash
mise run network:ssh
```

## Déploiement

L'hôte GCP doit être démarré (`mise run start` si nécessaire).

1. Créer les réseaux libvirt, le pool `lab` et la VM OVS :

```bash
mise run network:apply
```

Committer le fichier `.terraform.lock.hcl` de `infra/2-network/tofu/` s'il a été créé ou mis à jour.

2. Configurer Open vSwitch (la VM redémarre une fois pour appliquer le renommage `.link`) :

```bash
mise run network:ansible
```

En cas de recréation de la VM OVS, oublier son ancienne clé SSH :

```bash
mise run network:forget-key
```

Pour enchaîner `network:apply`, `network:ansible` et `network:proof` :

```bash
mise run network:up
```

## Contrôles et preuves

Les contrôles en lecture seule vérifient :

- **sur l'hôte** : chaque réseau est actif et configuré en démarrage automatique, `nat` effectue le NAT, l'hôte ne porte aucune adresse IP sur les segments isolés ;
- **dans OVS** : chaque carte et `mgmt` sont des ports de `br0` dans leur VLAN (le trunk sans étiquette d'accès), les cartes sont actives, `mgmt` est un port interne configuré en `10.50.10.2/24`.

```bash
# Contrôles seuls
mise run network:verify

# Contrôles + enregistrement dans report/preuves/network-verify.txt
mise run network:proof
```
