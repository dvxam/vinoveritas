# Étape 3 — Pare-feu FW01 (`infra/3-firewall`)

L'étape 3 crée **FW01**, le pare-feu et routeur du labo : une VM **Debian 13** construite par le module partagé `debian_vm`. cloud-init pose tout le réseau (WAN, trunk et une interface VLAN par zone) dès le premier démarrage ; Ansible configure ensuite le filtrage **nftables**, le DHCP des postes (**Kea**), le résolveur DNS (**Unbound**), l'heure (**chrony**) et l'envoi des journaux (**rsyslog**).

FW01 remplace pfSense, prévu par le sujet : ce choix est expliqué dans le rapport (contexte et mission 2). Il n'y a plus d'installation à la console ni d'ISO d'amorçage.

## Architecture

```mermaid
flowchart LR
    mac["Mac<br/>tofu, ansible"]

    subgraph host["lab-vm-host · KVM/libvirt"]
        nat["réseau nat<br/>(l'école)"]
        fw["FW01 (Debian 13)<br/>wan (DHCP)<br/>trunk : admin, serveurs, postes, sauvegarde"]
        ovs["VM OVS<br/>mgmt 10.50.10.2"]
    end

    mac -- "IAP, hôte, puis OVS (ProxyCommand)" --> ovs
    ovs -- "VLAN 10 : SSH 10.50.10.1 (F13)" --> fw
    fw -- "WAN, NAT sortant" --- nat
    fw == "seg-trunk 802.1Q" === ovs
```

Une fois FW01 en place, les VM des étapes suivantes sortent par lui dès leur création (dans la limite des règles), sans carte temporaire sur `nat`.

## Conception technique

### VM et réseau (`infra/3-firewall/tofu/`)

- **VM `fw01`** (module `infra/modules/debian_vm`) : 2 vCPU, 1 Gio de RAM, disque de 8 Gio sur l'image Debian 13 de l'étape 1.
- **Cartes**, nommées par cloud-init (`set-name`) d'après leur adresse MAC :
    - `wan` sur `nat` (MAC `02:50:00:00:00:00`), en DHCP, comme le réseau de l'école ;
    - `trunk` sur `seg-trunk` (MAC `02:50:00:00:00:01`), trunk 802.1Q vers OVS, sans adresse.
- **Interfaces VLAN** sur `trunk`, nommées d'après leur zone et portant la passerelle `.1` :

| Interface | VLAN | Adresse |
|---|---:|---|
| `admin` | 10 | `10.50.10.1/24` |
| `serveurs` | 20 | `10.50.20.1/24` |
| `postes` | 30 | `10.50.30.1/24` |
| `sauvegarde` | 40 | `10.50.40.1/24` |

Le module `debian_vm` accepte pour cela un nom par carte (`name`) et une table `vlans` (identifiant, carte parente, adresse). Les mêmes adresses figurent dans `infra/ansible/group_vars/all.yml` (`zones`).

### Configuration Ansible (`infra/3-firewall/ansible/`)

- **Chemin d'accès** : l'hôte n'ayant aucune adresse dans le labo, Ansible rebondit sur la VM OVS (`192.168.206.2`, port `mgmt` en VLAN 10) et joint FW01 sur `10.50.10.1` avec le compte `debian` (flux **F13**). SSH n'est ouvert que côté `admin`, jamais sur le WAN (X2).
- **Inventaire et variables partagés** : `infra/ansible/inventory.yml` et `infra/ansible/group_vars/all.yml` (zones, adresses fixes, réservation DHCP de CLIENT01) ; les données propres au pare-feu (ensembles d'adresses et de ports, règles) sont dans `infra/3-firewall/ansible/host_vars/`.
- **Rôle `firewall`** :
    - routage IPv4 activé, NAT sortant (masquerade) sur `wan` ;
    - **nftables** : politique par défaut `drop` journalisée en entrée et en transit, une règle par flux autorisé de la mission 2, commentée avec son identifiant (`F7 SMB FS01`…), des ensembles nommés à la place des alias pfSense (machines, `PRIVATE_NETS`, ports AD, ports Wazuh…) ;
    - `SORTIE_ADMIN` (flux F18) : nftables ne résout pas de noms, FW01 résout les noms autorisés chaque minute auprès d'Unbound et garde chaque adresse 24 heures (celles des miroirs, derrière un CDN, tournent) ;
    - **Kea** : DHCP sur `postes` seulement (`10.50.30.100` à `.199`, DNS = DC01, domaine `vinoveritas.local`), avec une seule réservation, celle de CLIENT01 (`10.50.30.100`), pour qu'Ansible sache le joindre ; les règles visent toujours toute la zone ;
    - **Unbound** : résolveur réservé à DC01 (F9), OVS et BACKUP01 (F19), fermé aux postes (X5) ;
    - **chrony** : source d'heure de DC01 (F9) ;
    - **rsyslog** : journaux du noyau (blocages nftables) et d'authentification envoyés à SIEM01 (`10.50.20.30:514`, F26) ;
    - SSH par clé seule.

## Règles temporaires (F21, F22)

Les règles **F21** (SSH d'ADMIN vers POSTES, pour configurer CLIENT01) et **F22** (SSH d'ADMIN01 vers BACKUP01) ne sont chargées que pendant une intervention. Elles sont ajoutées par la variable `firewall_enable` au moment d'appliquer les règles :

```bash
# Ouvre F21 le temps d'une intervention sur CLIENT01
mise run firewall:open-f21

# Retire toutes les règles temporaires
mise run firewall:close
```

`mise run client:up` (étape 7) ouvre F21, configure CLIENT01 puis referme F21, même en cas d'échec.

## Déploiement

L'hôte GCP doit être démarré (`mise run start`) et l'étape 2 en place.

```bash
# Crée la VM FW01 dans libvirt
mise run firewall:apply

# Configure nftables, Kea, Unbound, chrony et rsyslog
mise run firewall:ansible
```

Committer le fichier `.terraform.lock.hcl` de `infra/3-firewall/tofu/` s'il a été créé ou mis à jour.

Pour enchaîner `firewall:apply`, `firewall:ansible` et `firewall:proof` :

```bash
mise run firewall:up
```

Accès SSH à FW01 (rebond hôte + OVS) et nettoyage de la clé après une recréation :

```bash
mise run firewall:ssh
mise run firewall:forget-key
```

!!! warning "Passage de pfSense à FW01 sur un labo existant"
    FW01 reprend les adresses de pfSense (`10.50.x.1`) et les mêmes cartes (`nat`, `seg-trunk`). Sur un labo où pfSense tourne encore, détruire d'abord sa VM avec l'ancien code (état OpenTofu sous le préfixe `infra/3-pfsense/tofu` du bucket), avant `mise run firewall:apply`.

## Contrôles et preuves

Les contrôles en lecture seule (`tasks/verify.yml` du rôle `firewall`) vérifient l'adresse du WAN dans `nat` et la route par défaut, l'adresse de chaque interface VLAN, le routage activé, le chargement de chaque règle permanente et l'absence des règles temporaires, le NAT sortant, les services (Kea, Unbound, chrony, rsyslog, nftables) et leur configuration, SSH par clé seule et l'envoi des journaux vers SIEM01.

```bash
# Contrôles seuls
mise run firewall:verify

# Contrôles + enregistrement dans report/preuves/firewall-verify.txt
mise run firewall:proof
```
