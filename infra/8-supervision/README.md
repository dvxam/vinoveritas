# Étape 8 — La supervision, SUPERVISION01

Cette étape crée SUPERVISION01, qui surveille les autres machines avec Zabbix et lève une alerte quand l'une d'elles ne répond plus, qu'un service s'arrête ou qu'un disque se remplit.

La supervision dit si tout fonctionne. Repérer une attaque est le travail du SIEM (SIEM01, Wazuh).

Détails : [docs/labo/etape-8-supervision.md](../../docs/labo/etape-8-supervision.md).

## Ce que fait OpenTofu (`tofu/`)

Il crée la VM `supervision01` (Debian 13, 2 vCPU, 4 Gio) avec une seule carte, dans la zone SERVEURS.

```mermaid
flowchart LR
    sup["VM supervision01<br/>10.50.20.40"]
    ovs["VM ovs<br/>VLAN 20"]
    dc["DC01<br/>DNS 10.50.20.10"]
    fw["FW01<br/>passerelle 10.50.20.1"]

    sup -- "seg-supervision" --- ovs
    ovs --- dc
    ovs --- fw
```

Tout est dans `supervision.tf`, qui appelle le module [`debian_vm`](../modules/debian_vm/README.md). Le segment `seg-supervision` et son port OVS viennent de l'[étape 2](../2-network/README.md).

## Ce que fait Ansible (`ansible/`)

Sur SUPERVISION01, le rôle [partagé](../ansible/README.md) `debian_base`, puis `zabbix_server`. Sur chaque machine surveillée, `zabbix_agent`.

```mermaid
flowchart LR
    base["1. Base Debian"]
    db["2. PostgreSQL<br/>et schéma Zabbix"]
    web["3. Serveur et<br/>console HTTPS"]
    decl["4. Déclare machines,<br/>contrôles et alertes"]
    agents["5. Installe<br/>les agents"]
    verify["6. Contrôles<br/>lecture seule"]

    base --> db --> web --> decl --> agents --> verify
```

Voici ensuite comment les mesures circulent. C'est toujours l'agent qui appelle le serveur : il n'ouvre aucun port sur sa machine.

```mermaid
flowchart LR
    agents["Agents<br/>FW01, OVS, ADMIN01,<br/>DC01, FS01, CLIENT01"]
    zabbix["SUPERVISION01<br/>Zabbix"]
    admin["Zone ADMIN<br/>console"]

    agents -- "F28, TCP 10051<br/>chiffré (PSK)" --> zabbix
    admin -- "F29, HTTPS" --> zabbix
```

Ce qui est surveillé sur chaque machine est la table `zabbix_server_hosts` de `ansible/host_vars/supervision01.yml`.

## Lancer

```bash
mise run supervision:up       # OpenTofu, Ansible, puis contrôles et preuve
mise run supervision:client   # Agent de CLIENT01 (ouvre puis referme F21)
mise run supervision:web      # Console : https://localhost:8443
```
