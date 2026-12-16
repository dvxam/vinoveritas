# Étape 4 — Poste d'administration ADMIN01 (`infra/4-admin`)

L'étape 4 crée **ADMIN01**, le poste d'administration dédié (Debian 13, hors domaine), seul poste autorisé à administrer les autres machines (zone ADMIN, VLAN 10).

## Conception technique

### VM (`infra/4-admin/tofu/`)

- **VM `admin01`** (module `infra/modules/debian_vm`) : 2 vCPU, 2 Gio de RAM, disque de 20 Gio.
- Une seule carte, sur `seg-admin` (VLAN 10), en `10.50.10.10/24`, passerelle FW01 (`10.50.10.1`), DNS = DC01 (`10.50.20.10`, flux F12), suffixe `vinoveritas.local`. Aucune carte temporaire sur `nat` : ADMIN01 sort par FW01.

### Configuration Ansible (`infra/4-admin/ansible/`)

Le rôle `admin01` :

- passe les sources APT en **HTTPS** (F18 n'autorise que le port 443 vers `SORTIE_ADMIN`) et force APT en IPv4 ;
- tant que DC01 ne répond pas en DNS, résout les miroirs Debian sur FW01 (adresses présentes dans l'ensemble `SORTIE_ADMIN`) et les inscrit provisoirement dans `/etc/hosts` ; l'entrée est retirée dès que DC01 répond ;
- installe les outils d'administration en ligne de commande (Ansible, Git, `nc`, `dig`, `curl`, `jq`, client SSH) ;
- durcit SSH (clé seule, pas de connexion `root`).

L'administration des autres machines se fait en SSH depuis la zone ADMIN (F11, F13, F14) ; l'annuaire Samba AD s'administre avec `samba-tool` sur DC01.

## Déploiement

L'étape 3 (FW01) doit être en place.

```bash
mise run admin:apply
mise run admin:ansible

# Ou les deux, suivis des contrôles et de la preuve
mise run admin:up
```

Accès SSH à ADMIN01 et nettoyage de la clé après une recréation :

```bash
mise run admin:ssh
mise run admin:forget-key
```

## Contrôles et preuves

Les contrôles en lecture seule vérifient l'adresse en VLAN 10 (sans carte sur `nat`), la route par défaut par FW01, les sources APT en HTTPS, SSH par clé seule, la présence des outils, et depuis ADMIN01 les flux d'administration (SSH vers FW01 et OVS) ainsi que le refus du DNS de FW01 (réservé à OVS et BACKUP01, test T23).

```bash
mise run admin:verify

# Contrôles + enregistrement dans report/preuves/admin-verify.txt
mise run admin:proof
```
