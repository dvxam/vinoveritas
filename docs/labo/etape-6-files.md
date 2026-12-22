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

- **Cockpit** (rôles `cockpit` et `share_rights`), pour voir les fichiers et les droits dans le navigateur, voir [plus bas](#cockpit-fichiers-et-droits).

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

## Cockpit : fichiers et droits

Cockpit écoute sur `127.0.0.1:9090` de FS01. On l'atteint par un tunnel SSH, donc par le flux **F11** déjà ouvert : aucune règle n'est ajoutée sur FW01 ni sur FS01.

Une seule fois, donner un mot de passe local au compte `debian` (SSH reste par clé) :

```bash
mise run files:ssh sudo passwd debian
```

Puis ouvrir le tunnel et aller sur [https://localhost:9092](https://localhost:9092) (certificat auto-signé), compte `debian`, avec l'accès administrateur activé :

```bash
mise run files:web
```

| Page | Ce qu'elle montre |
|---|---|
| Navigateur de fichiers (`cockpit-files`) | Les fichiers des partages, dans `/srv/partages` |
| **Droits des partages** (`share_rights`) | Pour chaque utilisateur et chaque partage : écriture, lecture ou aucun accès, et le groupe qui donne ce droit |

La page des droits est en lecture seule. Elle ne lit pas la matrice d'Ansible, mais ce que FS01 applique : configuration de Samba, ACL de la racine de chaque partage, et membres des groupes demandés à DC01. Des ACL différentes posées sur un sous-dossier n'y apparaissent pas.

À savoir :

- **Cockpit contourne Samba** : un administrateur y voit tous les partages, et ses accès ne sont pas dans le journal `full_audit`. C'est un outil d'administration, pas un accès pour les utilisateurs. Les droits se changent dans `shares` (`infra/ansible/group_vars/all.yml`), qu'Ansible remet en place à chaque lancement.
- `cockpit-files` vient des backports (absent de Debian 13 stable) : les mises à jour automatiques de sécurité ne le couvrent pas. Cockpit lui-même vient de Debian stable, qui les reçoit.
- Les tunnels vers l'hôte (`mise run cockpit`) et vers FS01 partagent le cookie de `localhost` : se connecter à l'un peut déconnecter l'autre dans le même navigateur.

## Contrôles et preuves

`tasks/verify.yml` vérifie en lecture seule l'appartenance au domaine, chaque partage et ses groupes, les ACL attendues, le chiffrement imposé, SMB 1 désactivé et l'audit actif. Il vérifie aussi que Cockpit n'écoute que sur `127.0.0.1`, et que les droits en vigueur de chaque utilisateur sont exactement ceux de la matrice.

```bash
mise run files:verify

# Contrôles + enregistrement dans report/preuves/files-verify.txt
mise run files:proof
```
