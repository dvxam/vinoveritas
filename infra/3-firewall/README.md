# Étape 3 — Le pare-feu FW01

Cette étape crée FW01, le point de passage obligé entre les zones du labo et vers Internet.

Détails et règles temporaires : [docs/labo/etape-3-firewall.md](../../docs/labo/etape-3-firewall.md).

## Ce que fait OpenTofu (`tofu/`)

Il crée la VM `fw01` (Debian 13, 2 vCPU, 1 Gio) avec deux cartes. cloud-init pose tout le réseau au premier démarrage : une interface par VLAN, qui sert de passerelle à sa zone.

```mermaid
flowchart LR
    nat["Réseau nat<br/>vers Internet"]
    ovs["VM ovs"]

    subgraph fw["VM fw01"]
        wan["Carte wan<br/>adresse par DHCP"]
        trunk["Carte trunk<br/>sans adresse"]
        a["admin, VLAN 10<br/>10.50.10.1"]
        s["serveurs, VLAN 20<br/>10.50.20.1"]
        p["postes, VLAN 30<br/>10.50.30.1"]
        b["sauvegarde, VLAN 40<br/>10.50.40.1"]
    end

    nat --- wan
    trunk --- a
    trunk --- s
    trunk --- p
    trunk --- b
    ovs == "seg-trunk" === trunk
```

Tout est dans `fw01.tf`, qui appelle le module [`debian_vm`](../modules/debian_vm/README.md).

## Ce que fait Ansible (`ansible/`)

Le rôle `firewall` active le routage et installe les services de FW01. Un paquet n'est accepté que si un flux de la mission 2 l'autorise ; tout le reste est journalisé puis bloqué.

```mermaid
flowchart LR
    paquet["Paquet venant<br/>d'une zone"]
    regle{"Flux autorisé ?<br/>(F1, F7, F8…)"}
    ok["Transmis"]
    ko["Journalisé<br/>puis bloqué"]
    siem["SIEM01"]

    paquet --> regle
    regle -- "oui" --> ok
    regle -- "non" --> ko
    ko -- "rsyslog" --> siem
```

| Service | À quoi il sert |
|---|---|
| nftables | Filtre les flux et fait le NAT vers Internet |
| Kea | Donne leur adresse aux postes (DHCP, zone POSTES seulement) |
| Unbound | Résout les noms pour DC01, OVS et BACKUP01 |
| chrony | Donne l'heure à DC01 |
| rsyslog | Envoie les journaux à SIEM01 |
| SSH | Administration depuis la zone ADMIN, par clé seulement |

Les règles sont dans `ansible/host_vars/fw01.yml`, une entrée par flux.

ADMIN ne sort que vers quelques noms (F18). nftables ne connaît que des adresses, et celles des miroirs changent souvent : FW01 interroge Unbound chaque minute et garde chaque adresse 24 heures dans l'ensemble `sortie_admin`.

## Lancer

```bash
mise run firewall:up       # OpenTofu, Ansible, puis contrôles et preuve
mise run firewall:verify   # Contrôles seuls
```
