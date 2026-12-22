# Étape 9 — Le SIEM, SIEM01 (Wazuh)

Cette étape crée SIEM01, qui centralise les journaux des machines du labo avec Wazuh 4.14 et lève des alertes de sécurité : modifications des RIB fournisseurs, refus du pare-feu, tentatives latérales dans les VLAN, échecs d'authentification AD et changements sur les groupes privilégiés.

La supervision (SUPERVISION01, Zabbix) vérifie la disponibilité. Le SIEM détecte les comportements anormaux et les attaques (mission 7).

Détails : [docs/labo/etape-9-siem.md](../../docs/labo/etape-9-siem.md).

## Ce que fait OpenTofu (`tofu/`)

Il crée la VM `siem01` (Debian 13, 4 vCPU, 8 Gio, disque 50 Gio) avec une seule carte, dans la zone SERVEURS.

```mermaid
flowchart LR
    siem["VM siem01<br/>10.50.20.30"]
    ovs["VM ovs<br/>VLAN 20"]
    dc["DC01<br/>DNS 10.50.20.10"]
    fw["FW01<br/>passerelle 10.50.20.1"]

    siem -- "seg-siem" --- ovs
    ovs --- dc
    ovs --- fw
```

Tout est dans `siem.tf`, qui appelle le module [`debian_vm`](../modules/debian_vm/README.md). Le segment `seg-siem` et son port OVS viennent de l'[étape 2](../2-network/README.md).

## Ce que fait Ansible (`ansible/`)

Sur SIEM01, le rôle [partagé](../ansible/README.md) `debian_base`, puis `wazuh_server`. Sur chaque machine équipée d'un agent, `wazuh_agent`.

```mermaid
flowchart LR
    base["1. Base Debian<br/>et heure DC01"]
    stack["2. Assistant Wazuh 4.14<br/>indexer, manager,<br/>Filebeat, dashboard"]
    sec["3. Secrets admin<br/>et authd.pass,<br/>syslog FW01"]
    rules["4. Décodeurs, règles<br/>et agent.conf"]
    agents["5. Installe<br/>les agents"]
    verify["6. Contrôles<br/>lecture seule et<br/>wazuh-logtest"]

    base --> stack --> sec --> rules --> agents --> verify
```

Voici ensuite comment les journaux circulent. Les agents appellent SIEM01 et n'ouvrent aucun port ; FW01 envoie ses journaux par syslog (F26).

```mermaid
flowchart LR
    agents["Agents<br/>OVS, ADMIN01, DC01, FS01,<br/>SUPERVISION01, CLIENT01"]
    fw["FW01<br/>rsyslog"]
    siem["SIEM01<br/>Wazuh 4.14"]
    admin["Zone ADMIN<br/>console"]

    agents -- "F23, F25, VLAN 20<br/>TCP 1515 (enrôlement) et 1514 (AES)" --> siem
    fw -- "F26, UDP 514" --> siem
    admin -- "F25, HTTPS 443" --> siem
```

## Lancer

```bash
mise run dc:ansible     # Active l'audit JSON de Samba AD sur DC01
mise run siem:up        # OpenTofu, Ansible, puis contrôles et preuve
mise run siem:client    # Agent de CLIENT01 (ouvre puis referme F21)
mise run siem:web       # Console : https://localhost:8444
```
