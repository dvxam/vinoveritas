# Étape 6 — Le serveur de fichiers FS01

Cette étape crée FS01, qui remplace le NAS ouvert à tous par un partage par service, plus un partage commun.

Détails : [docs/labo/etape-6-files.md](../../docs/labo/etape-6-files.md).

## Ce que fait OpenTofu (`tofu/`)

Il crée la VM `fs01` (Debian 13, 2 vCPU, 2 Gio) avec une seule carte, dans la zone SERVEURS.

```mermaid
flowchart LR
    fs["VM fs01<br/>10.50.20.20"]
    ovs["VM ovs<br/>VLAN 20"]
    dc["DC01<br/>DNS 10.50.20.10"]
    fw["FW01<br/>passerelle 10.50.20.1"]

    fs -- "seg-fs" --- ovs
    ovs --- dc
    ovs --- fw
```

Tout est dans `fs.tf`, qui appelle le module [`debian_vm`](../modules/debian_vm/README.md).

## Ce que fait Ansible (`ansible/`)

Quatre rôles passent dans l'ordre : `debian_base` (mises à jour, SSH par clé, pare-feu local), `file_server`, `cockpit` (interface web) et `share_rights` (page des droits). Les trois premiers sont [partagés](../ansible/README.md). `file_server` déroule ces opérations :

```mermaid
flowchart LR
    heure["1. Prend l'heure<br/>de DC01"]
    join["2. Rejoint<br/>le domaine"]
    dirs["3. Crée un dossier<br/>par partage"]
    acl["4. Pose les droits<br/>(ACL)"]
    verify["5. Contrôles<br/>lecture seule"]

    heure --> join --> dirs --> acl --> verify
```

Voici ce qui se passe ensuite quand un utilisateur ouvre un partage :

```mermaid
flowchart LR
    poste["Poste"]
    smb["Samba<br/>SMB 3 chiffré obligatoire"]
    droit{"Membre d'un groupe<br/>du partage ?"}
    ok["Accès<br/>lecture ou écriture"]
    ko["Refus"]

    poste --> smb --> droit
    droit -- "oui" --> ok
    droit -- "non" --> ko
```

Les accès aux partages RH, Comptabilite et Commercial sont journalisés. La liste des partages et des droits est la table `shares` de `infra/ansible/group_vars/all.yml`.

## Voir les fichiers et les droits

Cockpit s'ouvre depuis le Mac, par un tunnel SSH. Il n'écoute que sur FS01 lui-même : aucun port n'est ouvert.

```mermaid
flowchart LR
    mac["Mac<br/>localhost:9092"]
    cockpit["Cockpit sur FS01<br/>127.0.0.1:9090"]
    files["Page des fichiers<br/>cockpit-files"]
    rights["Droits des partages<br/>share_rights"]
    sources["Samba, ACL<br/>et groupes du domaine"]

    mac -- "tunnel SSH" --> cockpit
    cockpit --> files
    cockpit --> rights --> sources
```

## Lancer

```bash
mise run files:up       # OpenTofu, Ansible, puis contrôles et preuve
mise run files:verify   # Contrôles seuls
mise run files:web      # Cockpit : https://localhost:9092
```
