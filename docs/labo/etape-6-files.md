# Étape 6 — Serveur de fichiers FS01 (`infra/6-files`)

L'étape 6 crée **FS01**, le serveur de fichiers qui remplace le NAS ouvert à tous : une VM **Debian 13** avec **Samba**, membre du domaine `vinoveritas.local`. Samba remplace le Windows Server 2022 prévu par le sujet (rapport, mission 5).

## Conception technique

### VM (`infra/6-files/tofu/`)

- **VM `fs01`** (module `infra/modules/debian_vm`), une carte sur `seg-fs` (VLAN 20) en `10.50.20.20/24`, passerelle FW01 (`10.50.20.1`), DNS = DC01 (`10.50.20.10`).

### Configuration Ansible (`infra/6-files/ansible/`)

- **Accès** : depuis la zone ADMIN, en SSH à travers FW01 (flux **F11**) ; rôle partagé `debian_base` comme DC01.
- **Jonction au domaine** (`net ads join`), avec winbind pour résoudre les comptes et les groupes du domaine.
- **Un partage par entrée de la matrice `shares`** (`infra/ansible/group_vars/all.yml`), dans un dossier racine réservé aux administrateurs :
    - accès au partage limité aux groupes `DL_<partage>_RW` (lecture-écriture) et `DL_<partage>_RO` (lecture seule) ;
    - ACL POSIX sur le dossier (et ACL par défaut, héritées) avec les mêmes groupes ;
    - énumération basée sur l'accès : un utilisateur ne voit que les partages qu'il peut ouvrir.
- **Chiffrement des échanges** imposé (SMB 3) ; SMB 1 désactivé.
- **Audit** des opérations sur les fichiers (module `full_audit` de Samba) envoyé au journal système, pour la collecte par SIEM01 (mission 7).

Le chiffrement au repos, les clichés et les quotas restent à traiter (rapport, mission 5).

## Déploiement

DC01 (étape 5) doit être en place : la jonction utilise le mot de passe d'`Administrator` de `infra/ansible/secrets/`.

```bash
mise run files:apply
mise run files:ansible

# Ou : apply, configuration, contrôles et preuve
mise run files:up
```

Accès SSH et nettoyage de la clé après une recréation :

```bash
mise run files:ssh
mise run files:forget-key
```

## Contrôles et preuves

`tasks/verify.yml` vérifie en lecture seule l'appartenance au domaine, chaque partage et ses groupes, les ACL attendues, le chiffrement imposé, SMB 1 désactivé et l'audit actif.

```bash
mise run files:verify

# Contrôles + enregistrement dans report/preuves/files-verify.txt
mise run files:proof
```
