# Étape 5 — Le contrôleur de domaine DC01

Cette étape crée DC01, qui porte le domaine `vinoveritas.local` : comptes, groupes, DNS et heure.

Détails : [docs/labo/etape-5-dc.md](../../docs/labo/etape-5-dc.md).

## Ce que fait OpenTofu (`tofu/`)

Il crée la VM `dc01` (Debian 13, 2 vCPU, 2 Gio) avec une seule carte, dans la zone SERVEURS.

```mermaid
flowchart LR
    dc["VM dc01<br/>10.50.20.10"]
    ovs["VM ovs<br/>VLAN 20"]
    fw["FW01<br/>passerelle 10.50.20.1"]

    dc -- "seg-dc" --- ovs
    ovs --- fw
```

Son DNS est lui-même une fois le domaine créé, et FW01 en secours avant cela. Tout est dans `dc.tf`, qui appelle le module [`debian_vm`](../modules/debian_vm/README.md).

## Ce que fait Ansible (`ansible/`)

Quatre rôles [partagés](../ansible/README.md) passent dans l'ordre :

```mermaid
flowchart LR
    base["1. debian_base<br/>mises à jour, SSH par clé,<br/>pare-feu local"]
    samba["2. samba_dc<br/>domaine, DNS, heure,<br/>politique de mots de passe"]
    dir["3. ad_directory<br/>OU, comptes, groupes"]
    web["4. ad_web<br/>interface web, par SSH"]
    verify["5. contrôles<br/>lecture seule"]

    base --> samba --> dir --> web --> verify
```

Les comptes et les droits viennent de `infra/ansible/group_vars/all.yml`. Un compte n'a jamais de droit direct : il passe par le groupe de son service. Exemple avec la comptabilité :

```mermaid
flowchart LR
    user["Compte<br/>claire.martin"]
    gg["Groupe du service<br/>GG_Comptabilite"]
    dl["Groupe du partage<br/>DL_Comptabilite_RW"]
    share["Partage Comptabilite<br/>sur FS01 (étape 6)"]

    user --> gg --> dl --> share
```

Un membre ajouté à la main dans l'un de ces groupes est retiré au lancement suivant. Le mot de passe initial se déduit du login (`Claire.Martin-2026`) et doit être changé à la première connexion.

## Lancer

```bash
mise run dc:up       # OpenTofu, Ansible, puis contrôles et preuve
mise run dc:verify   # Contrôles seuls
mise run dc:web      # Interface web de l'annuaire : http://localhost:9091
```
