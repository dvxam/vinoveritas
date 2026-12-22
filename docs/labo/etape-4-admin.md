# Étape 4 — Le poste d'administration (ADMIN01)

**ADMIN01** est le poste dédié à l'équipe informatique pour administrer les serveurs, le pare-feu et le commutateur.

Il reste volontairement **hors du domaine** et isolé dans la zone `ADMIN` : même si l'annuaire ou un poste de bureau venait à être compromis, la machine qui pilote l'infrastructure reste à l'écart.

!!! abstract "En bref"
    - **Rôle** : poste d'administration unique pour piloter `FW01`, `OVS`, `DC01`, `FS01`, `SUPERVISION01` et les autres serveurs.
    - **Emplacement** : zone `ADMIN` (VLAN 10, `10.50.10.10`), hors domaine.
    - **Risques traités** : administration depuis des postes bureautiques exposés, vol de privilèges ([Mission 2 — Zones](../rapport/mission-2.md#m2-zones)).
    - **Déployer** : `mise run up admin` · **Vérifier** : `mise run verify admin`

## Comment il s'insère dans le réseau

```mermaid
flowchart LR
    admin["ADMIN01<br/>10.50.10.10"]
    ovs["OVS<br/>VLAN 10"]
    fw["FW01<br/>10.50.10.1"]
    srv["Zone SERVEURS<br/>DC01 · FS01 · SUPERVISION01"]
    net["Internet<br/>(HTTPS filtré)"]

    admin -- "seg-admin" --- ovs
    ovs --- fw
    fw -- "Administration SSH" --> srv
    fw -- "Mises à jour autorisées" --> net
```

L'administration des serveurs se fait en SSH par clé depuis la zone `ADMIN` ; l'annuaire Active Directory s'administre avec `samba-tool` sur `DC01`.

## Déployer et utiliser

**Prérequis** : `FW01` (étape 3) doit être en place.

```bash
mise run up admin       # Crée ADMIN01, installe ses outils et enregistre la preuve
mise run ssh admin01    # Ouvre une session SSH sur ADMIN01 (équivalent : mise run ssh admin)
```

Pour lancer OpenTofu ou Ansible séparément, ou oublier la clé SSH après recréation :

```bash
mise run apply admin
mise run ansible admin
mise run forget-key admin01
```

### Ce qui est vérifié automatiquement

`mise run verify admin` (et `mise run proof admin`, enregistrée en [Annexe B](../rapport/annexe-b.md)) contrôle en lecture seule :

- l'adresse en zone `ADMIN` (sans carte temporaire sur `nat`) et la route par défaut par `FW01` ;
- le passage des dépôts de paquets en HTTPS et le durcissement SSH (clé uniquement, sans `root`) ;
- la présence des outils d'administration ;
- depuis `ADMIN01`, l'accès SSH vers `FW01` et `OVS` ainsi que le refus du DNS de `FW01` (réservé à `OVS` et `BACKUP01`).

---

## Sous le capot (détails techniques)

??? info "Machine virtuelle — OpenTofu (`infra/4-admin/tofu/`)"
    - **VM `admin01`** (`admin.tf`, module `infra/modules/debian_vm`) : Debian 13, 2 vCPU, 2 Gio de RAM, disque 20 Gio.
    - **Réseau** : une seule carte sur `seg-admin` (VLAN 10), IP `10.50.10.10/24`, passerelle `FW01` (`10.50.10.1`), DNS = `DC01` (`10.50.20.10`, flux F12), suffixe `vinoveritas.local`. Aucune carte sur `nat`.

??? info "Configuration et amorçage DNS — Ansible (`infra/4-admin/ansible/`)"
    `DC01` n'existe pas encore au moment où l'étape 4 s'exécute pour la première fois, bien qu'il soit configuré comme DNS d'`ADMIN01`. Le rôle `admin01` gère automatiquement cette phase transitoire :

    ```mermaid
    flowchart TB
        apt["Sources APT en HTTPS (IPv4)<br/>FW01 n'autorise que 443 vers SORTIE_ADMIN (F18)"]
        test{"DC01 répond<br/>en DNS ?"}
        tmp["Résout les miroirs Debian sur FW01<br/>et les inscrit provisoirement dans /etc/hosts"]
        clean["Retire les entrées provisoires<br/>de /etc/hosts"]
        tools["Installe Ansible, Git, dig, nc, curl, jq,<br/>clients LDAP, Kerberos et SMB"]
        ssh["Durcit SSH : clé seule, pas de root"]

        apt --> test
        test -- "non" --> tmp --> tools
        test -- "oui" --> clean --> tools
        tools --> ssh
    ```

    - Flux d'administration autorisés depuis la zone `ADMIN` : vers les serveurs (`F11`), `FW01` (`F13`) et `OVS` (`F14`). Le contrôle vérifie aussi le refus du DNS direct de `FW01` (test `T23`).

??? note "Code source et correspondance dans le rapport"
    - Dossier IaC : `infra/4-admin/` (`tofu/admin.tf`, `ansible/admin.yml`, rôle `admin01`)
    - Contrôles : `infra/4-admin/ansible/roles/admin01/tasks/verify.yml`
    - Rapport : [Mission 2 — Zones](../rapport/mission-2.md#m2-zones) · [Annexe A](../rapport/annexe-a.md) · [Annexe B](../rapport/annexe-b.md)
