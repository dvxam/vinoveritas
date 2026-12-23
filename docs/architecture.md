# Architecture en un coup d'œil

L'infrastructure de **Vino Veritas** repose sur une idée simple : plutôt que de placer tous les ordinateurs et serveurs dans une seule grande pièce, le réseau est découpé en **cinq zones étanches** reliées par un gardien unique, le pare-feu **FW01**.

---

## Les cinq zones et leurs machines

On peut voir le réseau comme un immeuble à cinq zones dont les portes sont contrôlées par `FW01` :

```mermaid
flowchart TB
    net["Internet"]
    fw["FW01 — Pare-feu et routeur<br/>Point de passage obligé"]

    subgraph z10["Zone 10 · ADMIN"]
        admin["ADMIN01<br/>Poste d'administration"]
        ovs["OVS<br/>Commutateur réseau"]
    end

    subgraph z20["Zone 20 · SERVEURS"]
        dc["DC01<br/>Annuaire & comptes"]
        fs["FS01<br/>Serveur de fichiers"]
        sup["SUPERVISION01<br/>Supervision Zabbix"]
        siem["SIEM01<br/>Journaux Wazuh"]
        ia["IA01<br/>Assistant local"]
    end

    subgraph z30["Zone 30 · POSTES"]
        cli["CLIENT01<br/>Poste collaborateur"]
    end

    subgraph z40["Zone 40 · SAUVEGARDE"]
        bkp["BACKUP01<br/>Sauvegardes hors domaine"]
    end

    subgraph z60["Zone 60 · DMZ"]
        portail["PORTAIL01<br/>Portail HTTPS"]
        nc["NEXTCLOUD01<br/>Nextcloud"]
    end

    net --- fw
    fw --- z10
    fw --- z20
    fw --- z30
    fw --- z40
    fw --- z60
```

| Zone | Ce qu'elle contient | Règle simple |
|---|---|---|
| **ADMIN** *(VLAN 10)* | `ADMIN01` (poste d'administration), `OVS` (commutateur), patte admin de `FW01` | Seule zone autorisée à administrer les autres machines |
| **SERVEURS** *(VLAN 20)* | `DC01` (annuaire), `FS01` (fichiers), `SUPERVISION01` (Zabbix), `SIEM01` (Wazuh), `IA01` (assistant) | Cœur des services de l'entreprise ; accessible uniquement sur les ports utiles |
| **POSTES** *(VLAN 30)* | `CLIENT01` (et les postes des 30 collaborateurs) | Ne parle qu'à l'annuaire, au serveur de fichiers, à l'assistant, à Zabbix et à Internet (web) |
| **SAUVEGARDE** *(VLAN 40)* | `BACKUP01` (restic) | Isolée et hors domaine pour survivre à une compromission du reste du réseau |
| **DMZ** *(VLAN 60)* | `PORTAIL01` (nginx), `NEXTCLOUD01` (Nextcloud) | Seule zone joignable de l'extérieur, en HTTPS ; n'atteint que l'annuaire et les fichiers |

*La justification sécurité de ce découpage et la matrice complète des flux autorisés/refusés sont détaillées dans la [Mission 2 du rapport](rapport/mission-2.md#m2-zones).*

---

## Plan d'adressage et étapes du labo

Tout le réseau interne de Vino Veritas utilise la plage `10.50.0.0/16` (domaine `vinoveritas.local`).

### Zones et adresses

| VLAN | Zone | Réseau | Passerelle (`FW01`) | Machines |
|---:|---|---|---|---|
| **10** | `ADMIN` | `10.50.10.0/24` | `10.50.10.1` | `FW01` (`.1`), `OVS` (`.2`), `ADMIN01` (`.10`) |
| **20** | `SERVEURS` | `10.50.20.0/24` | `10.50.20.1` | `DC01` (`.10`), `FS01` (`.20`), `SIEM01` (`.30`), `SUPERVISION01` (`.40`), `IA01` (`.50`) |
| **30** | `POSTES` | `10.50.30.0/24` | `10.50.30.1` | DHCP `.100`–`.199` (réservation `.100` pour `CLIENT01`), DNS = `DC01` |
| **40** | `SAUVEGARDE` | `10.50.40.0/24` | `10.50.40.1` | `BACKUP01` (`.10`) |
| **60** | `DMZ` | `10.50.60.0/24` | `10.50.60.1` | `PORTAIL01` (`.10`), `NEXTCLOUD01` (`.20`) |

Toutes ces valeurs sont déclarées une seule fois dans `infra/ansible/group_vars/all.yml`, avec les comptes utilisateurs (`ad_users`) et la matrice des partages (`shares`).

### Correspondance avec les 12 étapes du labo

| Étape | Dossier | Machine | Système | Rôle |
|---:|---|---|---|---|
| 1 | `infra/1-host` | `lab-vm-host` | Debian 13 | Hôte de virtualisation sur Google Cloud *(maquette uniquement)* |
| 2 | `infra/2-network` | `OVS` | Debian 13 | Réseaux isolés et commutateur Open vSwitch (VLAN 10 à 60) |
| 3 | `infra/3-firewall` | `FW01` | Debian 13 | Pare-feu (`nftables`), DHCP (`Kea`), DNS (`Unbound`), NTP, journaux |
| 4 | `infra/4-admin` | `ADMIN01` | Debian 13 | Poste d'administration dédié, hors domaine |
| 5 | `infra/5-dc` | `DC01` | Debian 13 | Contrôleur de domaine Samba AD (`vinoveritas.local`), DNS, comptes, groupes |
| 6 | `infra/6-files` | `FS01` | Debian 13 | Serveur de fichiers Samba : partages par service, droits, SMB 3 chiffré, audit |
| 7 | `infra/7-client` | `CLIENT01` | Ubuntu Desktop 26.04 | Poste collaborateur joint au domaine, sans droits d'administration |
| 8 | `infra/8-supervision` | `SUPERVISION01` | Debian 13 | Serveur Zabbix 7.0 LTS et agents actifs chiffrés sur toutes les machines |
| 9 | `infra/9-siem` | `SIEM01` | Debian 13 | Serveur Wazuh 4.14, agents, syslog FW01 et règles de détection sécurité |
| 10 | `infra/10-backup` | `BACKUP01` | Debian 13 | Sauvegardes restic chiffrées de `FS01` et de l'annuaire, hors domaine |
| 11 | `infra/11-nextcloud` | `PORTAIL01`, `NEXTCLOUD01` | Debian 13 | Portail HTTPS et Nextcloud en DMZ, pour les commerciaux itinérants |
| 12 | `infra/12-ia` | `IA01` | Debian 13 | Assistant local (Ollama, Open WebUI) sur les documents des partages, selon les droits de chacun |

!!! tip "Choix des systèmes d'exploitation"
    Toutes les machines tournent sous **Debian 13**, sauf le poste utilisateur **CLIENT01** sous **Ubuntu Desktop**. Ce choix remplace pfSense et Windows prévus par le sujet tout en conservant le domaine Active Directory et les exigences du TP ([Contexte — Écart au sujet](rapport/contexte.md#ctx-ecart)).

---

## Sous le capot (la maquette cloud et ses accès)

??? info "Comment tourne la maquette sur Google Cloud (KVM, OVS, FW01)"
    L'infrastructure de Vino Veritas est exécutée à l'intérieur d'une seule VM Google Cloud (`lab-vm-host`, projet `vinoveritas-1312`, région `europe-west9`) dotée de la virtualisation imbriquée (KVM/libvirt).

    ```mermaid
    flowchart LR
        mac["Poste Mac<br/>mise, tofu, ansible, gcloud"]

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

    - **Aucune adresse IP publique** ni port ouvert sur Internet ; la sortie passe par **Cloud NAT**, et l'accès administratif se fait exclusivement par **IAP**.
    - **Équivalence VMware / KVM** : chaque VM est raccordée à son propre segment libvirt isolé (`seg-admin`, `seg-dc`, `seg-fs`, `seg-siem`, `seg-supervision`, `seg-cli`, `seg-backup`, plus `seg-trunk` vers FW01), sans adresse sur l'hôte — équivalent exact des *LAN Segments* VMware. L'hôte KVM est uniquement la maquette et n'est pas inventorié comme actif de Vino Veritas ; Open vSwitch représente un vrai commutateur et reste un actif.
    - **Plages réservées (sans chevauchement)** :
      - `10.10.0.0/24` : sous-réseau GCP de `lab-vm-host` ;
      - `192.168.206.0/24` : réseau libvirt `nat` (simule le réseau de l'école, passerelle `.1`, DHCP `.100`–`.199`, MTU `1460`) ;
      - `10.50.0.0/16` : réseau interne Vino Veritas (`vinoveritas.local`).
    - Toutes les VM (étapes 2 à 11) sont créées par le module partagé `infra/modules/debian_vm/` (cloud-init) et les serveurs Debian partagent le rôle `debian_base` (`infra/ansible/roles/`).

??? info "Chaîne de connexion SSH et tunnels (`infra/ssh_config`)"
    L'hôte KVM n'a aucune adresse dans le réseau `10.50.0.0/16` : pour atteindre les machines internes, les connexions rebondissent sur la VM `OVS` (carte temporaire `192.168.206.2` + port interne `mgmt` en VLAN 10 `10.50.10.2`), puis traversent `FW01` pour les zones `SERVEURS` et `POSTES`. `BACKUP01` demande un rebond de plus par `ADMIN01`, seule machine admise par F22.

    ```mermaid
    flowchart LR
        mac["Mac"]
        iap["IAP"]
        host["lab-vm-host"]
        ovs["OVS<br/>192.168.206.2 / 10.50.10.2"]
        z10["FW01 · ADMIN01<br/>(VLAN 10)"]
        fw["À travers FW01"]
        others["DC01 · FS01 · SUPERVISION01 · SIEM01<br/>CLIENT01 *(si F21 ouverte)*"]

        mac --> iap --> host --> ovs
        ovs --> z10
        ovs --> fw --> others
    ```

    Toute cette chaîne est centralisée dans un seul fichier, **`infra/ssh_config`** (`StrictHostKeyChecking accept-new`, inclusion de `~/.ssh/config`) — aucune entrée manuelle à ajouter dans `~/.ssh/config` :

    - **`infra/bin/lab-ssh`** exécute `ssh -F infra/ssh_config` : il est utilisé par le fournisseur OpenTofu `libvirt` (`qemu+sshcmd://lab-vm-host/system`), par les sessions interactives (`mise run ssh <machine>`) et par les tunnels web (`mise run cockpit`, `mise run files:web`, `mise run supervision:web`, `mise run siem:web`).
    - **`infra/ansible/inventory.yml`** s'appuie sur le même `infra/ssh_config` pour tous les playbooks Ansible.
    - **`infra/bin/lab`** accepte indifféremment le nom d'une étape (`dc`, `files`, `supervision`, `siem`) ou d'une machine (`dc01`, `fs01`, `supervision01`, `siem01`) pour `mise run ssh` et `mise run forget-key`.
