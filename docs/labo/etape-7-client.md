# Étape 7 — Poste client CLIENT01 (`infra/7-client`)

L'étape 7 crée **CLIENT01**, le poste utilisateur représentatif des bureaux et du chai : **Ubuntu Desktop 26.04 LTS**, joint au domaine `vinoveritas.local` avec **realmd** et **SSSD**. Ubuntu remplace le Windows 11 prévu par le sujet (rapport, missions 4 et 6).

## Conception technique

### VM (`infra/7-client/tofu/`)

- **Image** : image cloud Ubuntu 26.04 (serveur), téléchargée par l'étape 1 (rôle `images`) à côté de l'image Debian ; le bureau est installé ensuite par Ansible.
- **VM `client01`** (module `infra/modules/debian_vm`, avec l'image Ubuntu en image de base) : une carte sur `seg-cli` (VLAN 30), MAC `02:50:00:00:30:10`, en **DHCP** servi par FW01. libvirt ne voit pas ce bail (`wait = false`).
- **Adresse** : Kea réserve `10.50.30.100` à cette seule MAC, pour qu'Ansible sache joindre le poste avant qu'il soit inscrit dans le DNS du domaine. Les règles de FW01 visent toujours toute la zone POSTES.

### Configuration Ansible (`infra/7-client/ansible/`)

- **Accès** : compte `ubuntu`, depuis la zone ADMIN par la règle **temporaire F21** (SSH d'ADMIN vers POSTES), ouverte seulement pendant l'intervention.
- **Bureau** Ubuntu installé sur l'image serveur, puis redémarrage pour afficher l'écran de connexion. La VM a une carte graphique `virtio`, pour une meilleure résolution dans la console de Cockpit.
- **Jonction au domaine** (`realm join`) dans l'OU `Postes`, SSSD pour l'ouverture de session des comptes du domaine (création du dossier personnel à la première connexion).
- **Comptes d'administration du domaine refusés** à l'ouverture de session sur le poste (mesure 7).
- **Droits d'administration locaux** réservés au compte d'administration du poste : aucun compte du domaine dans `sudo` (constat de l'audit, mesure 1).
- **Mises à jour automatiques** et pare-feu local.

## Déploiement

FW01 (étape 3) et DC01 (étape 5) doivent être en place.

```bash
# Ouvre F21, crée et configure CLIENT01, enregistre la preuve, puis referme F21
mise run client:up
```

Pour lancer une étape seule, ouvrir puis refermer F21 à la main :

```bash
mise run firewall:open-f21
mise run client:ansible
mise run firewall:close
```

Accès SSH (F21 ouverte) et nettoyage de la clé après une recréation :

```bash
mise run client:ssh
mise run client:forget-key
```

## Contrôles et preuves

`tasks/verify.yml` vérifie en lecture seule l'appartenance au domaine, l'adresse et le DNS reçus du DHCP (DNS = DC01), le refus des comptes d'administration du domaine et le contenu du groupe `sudo`. Les contrôles demandent F21 ouverte.

```bash
mise run firewall:open-f21
mise run client:proof      # -> report/preuves/client-verify.txt
mise run firewall:close
```
