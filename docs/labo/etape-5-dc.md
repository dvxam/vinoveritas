# Étape 5 — Contrôleur de domaine DC01 (`infra/5-dc`)

L'étape 5 crée **DC01**, contrôleur du domaine `vinoveritas.local` : une VM **Debian 13** avec **Samba AD DC** (annuaire, Kerberos, DNS interne). Samba remplace le Windows Server 2022 prévu par le sujet ; ce choix et ses limites sont expliqués dans le rapport (mission 4).

## Conception technique

### VM (`infra/5-dc/tofu/`)

- **VM `dc01`** (module `infra/modules/debian_vm`), une carte sur `seg-dc` (VLAN 20) en `10.50.20.10/24`, passerelle FW01 (`10.50.20.1`).
- Avant que Samba ne réponde, DC01 résout les noms par FW01 (F9) ; il utilise ensuite son propre DNS.

### Configuration Ansible (`infra/5-dc/ansible/`)

- **Accès** : depuis la zone ADMIN (rebond par OVS), en SSH à travers FW01 (flux **F11**).
- **Rôle partagé `debian_base`** (`infra/ansible/roles/`) : réglages communs aux serveurs Debian (APT en HTTPS, F10 n'autorisant que le port 443 ; SSH par clé seule ; mises à jour automatiques ; pare-feu local).
- **Provisionnement du domaine** (`samba-tool domain provision`) : royaume `VINOVERITAS.LOCAL`, domaine NetBIOS `VINOVERITAS`, DNS interne de Samba avec FW01 comme redirecteur pour les noms hors du domaine (F9).
- **Heure** : chrony prend l'heure de FW01 (F9) et la sert au domaine, avec la signature NTP de Samba (Kerberos refuse un écart de plus de 5 minutes).
- **Annuaire**, à partir des données partagées de `infra/ansible/group_vars/all.yml` :
    - une OU par service sous `Utilisateurs`, et les OU `Administrateurs`, `Groupes` et `Postes` ;
    - un compte nominatif par personne (`ad_users`), dans l'OU et le groupe global `GG_<service>` de son service, avec un mot de passe initial déduit du login, à changer à la première connexion ;
    - un compte `adm-<login>` pour chaque membre du service Informatique marqué `admin: true`, membre de `Domain Admins` ;
    - les groupes `DL_<partage>_RW` et `DL_<partage>_RO` de la matrice des droits (`shares`, mission 5) ;
    - la politique de mots de passe du domaine ;
    - des enregistrements DNS fixes pour les machines hors du domaine (FW01, OVS, ADMIN01, SIEM01, SUPERVISION01, BACKUP01).

## Secrets

Le mot de passe d'`Administrator` est généré au premier lancement dans `infra/ansible/secrets/ad-administrator-password` (ignoré par Git). Il sert aussi aux étapes 6 et 7 (jonction au domaine). Les autres comptes ont un mot de passe initial déduit du login : [Mots de passe et accès](mots-de-passe.md).

## Interface web de l'annuaire

**LDAP Account Manager** (LAM, rôle `ad_web`) affiche les comptes, les groupes, les machines et les OU dans un navigateur. Il est installé sur DC01, mais n'écoute que sur `127.0.0.1` : on y accède par SSH, sans règle de plus sur FW01.

```bash
mise run dc:web
```

La commande reste au premier plan : ouvrir [http://localhost:9091](http://localhost:9091), choisir `Administrator` et saisir [son mot de passe](mots-de-passe.md), puis fermer avec `Ctrl-C`. Un compte `adm-` n'est accepté qu'après avoir changé son mot de passe initial.

!!! warning "Ansible reste la référence"
    Au lancement suivant, Ansible retire les membres ajoutés à la main dans les groupes `GG_`, `DL_` et `Domain Admins`. Un compte créé dans LAM reste, mais il manquerait dans un labo reconstruit : pour un changement durable, modifier `infra/ansible/group_vars/all.yml`.

Les pages de réglages de LAM sont fermées : sa configuration est dans le rôle.

## Déploiement

FW01 (étape 3) doit être en place.

```bash
mise run dc:apply
mise run dc:ansible

# Ou : apply, configuration, contrôles et preuve
mise run dc:up
```

Accès SSH et nettoyage de la clé après une recréation :

```bash
mise run dc:ssh
mise run dc:forget-key
```

## Contrôles et preuves

`tasks/verify.yml` vérifie en lecture seule le rôle de contrôleur du domaine, la résolution d'un nom du domaine et d'un nom Internet, les OU, les comptes et leurs groupes, le contenu de `Domain Admins` (seulement `Administrator` et les comptes `adm-`) et les enregistrements DNS fixes.

```bash
mise run dc:verify

# Contrôles + enregistrement dans report/preuves/dc-verify.txt
mise run dc:proof
```
