# Étape 4 — Le poste d'administration ADMIN01

Cette étape crée ADMIN01, le poste réservé à l'administration des autres machines. Il reste hors du domaine.

Détails : [docs/labo/etape-4-admin.md](../../docs/labo/etape-4-admin.md).

## Ce que fait OpenTofu (`tofu/`)

Il crée la VM `admin01` (Debian 13, 2 vCPU, 2 Gio) avec une seule carte, dans la zone ADMIN.

```mermaid
flowchart LR
    admin["VM admin01<br/>10.50.10.10"]
    ovs["VM ovs<br/>VLAN 10"]
    fw["FW01<br/>passerelle 10.50.10.1"]
    dc["DC01<br/>DNS 10.50.20.10"]
    net["Internet"]

    admin -- "seg-admin" --- ovs
    ovs --- fw
    fw --- dc
    fw --- net
```

Tout est dans `admin.tf`, qui appelle le module [`debian_vm`](../modules/debian_vm/README.md).

## Ce que fait Ansible (`ansible/`)

Le rôle `admin01` installe les outils d'administration et durcit SSH. DC01 n'existe pas encore à cette étape alors qu'il est le DNS d'ADMIN01 : le rôle passe donc par FW01 en attendant.

```mermaid
flowchart TB
    apt["Sources APT en HTTPS<br/>(FW01 ne laisse sortir que le port 443)"]
    test{"DC01 répond<br/>en DNS ?"}
    tmp["Adresses des miroirs Debian<br/>résolues sur FW01, notées dans /etc/hosts"]
    clean["Entrées provisoires<br/>retirées de /etc/hosts"]
    tools["Outils : Ansible, Git, dig,<br/>clients LDAP, Kerberos et SMB"]
    ssh["SSH par clé seulement,<br/>sans connexion root"]

    apt --> test
    test -- "non" --> tmp --> tools
    test -- "oui" --> clean --> tools
    tools --> ssh
```

## Lancer

```bash
mise run admin:up       # OpenTofu, Ansible, puis contrôles et preuve
mise run admin:verify   # Contrôles seuls
```
