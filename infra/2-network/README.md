# Étape 2 — Les réseaux et le commutateur

Cette étape pose le câblage du labo : des réseaux isolés, et une VM Open vSwitch (OVS) qui joue le rôle du commutateur.

Détails et table des ports : [docs/labo/etape-2-network.md](../../docs/labo/etape-2-network.md).

## Ce que fait OpenTofu (`tofu/`)

Il crée dans libvirt, sur la VM hôte, les réseaux, le dossier des disques (pool `lab`) et la VM `ovs`. Chaque segment `seg-*` est l'équivalent d'un câble entre une machine et le commutateur.

```mermaid
flowchart LR
    net["Internet"]

    subgraph host["lab-vm-host, libvirt"]
        nat["Réseau nat<br/>192.168.206.0/24"]
        ovs["VM ovs<br/>1 vCPU, 1 Gio"]
        trunk["seg-trunk"]
        segs["seg-admin, seg-dc, seg-fs<br/>seg-siem, seg-supervision,<br/>seg-cli, seg-backup"]
        pool[("Pool lab<br/>disques des VM")]
    end

    net --- nat
    nat -- "192.168.206.2<br/>carte temporaire" --- ovs
    ovs --- trunk
    ovs --- segs
    pool -. "disque" .- ovs
```

| Fichier | Rôle |
|---|---|
| `network.tf` | Réseau `nat` et les sept segments |
| `pool.tf` | Pool `lab`, où vont les disques des VM |
| `ovs.tf` | VM `ovs`, avec une carte par segment |

## Ce que fait Ansible (`ansible/`)

Il installe Open vSwitch dans la VM, puis range chaque carte dans son VLAN. Les machines de VLAN différents ne se parlent alors plus directement : elles doivent passer par FW01 (étape 3).

```mermaid
flowchart LR
    fw["seg-trunk<br/>vers FW01"]
    br0["Pont br0"]
    v10["VLAN 10, ADMIN<br/>seg-admin et mgmt (10.50.10.2)"]
    v20["VLAN 20, SERVEURS<br/>seg-dc, seg-fs, seg-siem,<br/>seg-supervision"]
    v30["VLAN 30, POSTES<br/>seg-cli"]
    v40["VLAN 40, SAUVEGARDE<br/>seg-backup"]

    fw == "trunk : tous les VLAN" === br0
    br0 --- v10
    br0 --- v20
    br0 --- v30
    br0 --- v40
```

Le rôle `ovs` procède ainsi :

1. il installe Open vSwitch ;
2. il renomme chaque carte d'après son segment, ce qui demande un redémarrage ;
3. il crée le pont `br0`, y branche les cartes et fixe leur VLAN ;
4. il donne au port `mgmt` l'adresse d'administration du commutateur.

Le rôle `networks` ne fait que contrôler, depuis l'hôte, les réseaux créés par OpenTofu.

## Lancer

```bash
mise run network:up       # OpenTofu, Ansible, puis contrôles et preuve
mise run network:verify   # Contrôles seuls
```
