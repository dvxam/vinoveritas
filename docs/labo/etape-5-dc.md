# Étape 5 — L'annuaire et les comptes (DC01)

**DC01** est le contrôleur du domaine `vinoveritas.local` : il remplace les comptes locaux éparpillés et partagés par un **annuaire central** (Active Directory, servi par Samba).

Chaque collaborateur dispose de son propre compte, rangé dans son service. Les membres de l'équipe informatique ont en plus un **compte d'administration séparé** (`adm-*`) pour ne jamais mélanger travail quotidien et droits élevés.

!!! abstract "En bref"
    - **Rôle** : annuaire Active Directory (comptes, groupes, politique de mots de passe), DNS interne et horloge du domaine.
    - **Emplacement** : zone `SERVEURS` (VLAN 20, `10.50.20.10`).
    - **Risques traités** : comptes partagés, mots de passe faibles, mélange entre compte bureautique et compte administrateur ([Mission 4 — Active Directory](../rapport/mission-4.md)).
    - **Déployer** : `mise run up dc` · **Vérifier** : `mise run verify dc`

## Comment sont organisés les droits (principe AGDLP)

On ne donne jamais un droit directement à une personne : un collaborateur appartient au groupe de son service (`GG_*`), qui appartient lui-même au groupe d'accès d'un dossier partagé (`DL_*`). Si quelqu'un change de service, il suffit de le déplacer de groupe.

```mermaid
flowchart LR
    user["Compte nominatif<br/>claire.martin"]
    gg["Groupe du service<br/>GG_Comptabilite"]
    dl["Groupe du partage<br/>DL_Comptabilite_RW"]
    share["Partage Comptabilite<br/>sur FS01 (étape 6)"]

    user --> gg --> dl --> share
```

Tout membre ajouté manuellement en dehors du code dans l'un de ces groupes est retiré automatiquement au passage suivant d'Ansible.

## Déployer et utiliser

**Prérequis** : `FW01` (étape 3) doit être en place.

```bash
mise run up dc       # Crée DC01, provisionne le domaine, les comptes et la preuve
mise run ssh dc01    # Ouvre une session SSH sur DC01 (équivalent : mise run ssh dc)
```

Pour lancer OpenTofu ou Ansible séparément, ou oublier la clé SSH après recréation :

```bash
mise run apply dc
mise run ansible dc
mise run forget-key dc01
```

### Comptes et mots de passe

- Le mot de passe aléatoire d'`Administrator` est généré au premier lancement dans `infra/ansible/secrets/ad-administrator-password` (hors Git). Il sert automatiquement aux étapes 6 et 7 pour joindre `FS01` et `CLIENT01` au domaine.
- Les comptes nominatifs reçoivent un mot de passe initial déduit du login (`Claire.Martin-2026`), à changer à la première connexion. Pour tout consulter ou réinitialiser un compte : [Mots de passe et accès](mots-de-passe.md) ou `mise run passwords`.

### Sauvegarde et restauration de l'annuaire

Chaque nuit à 2 h, `DC01` archive son annuaire (comptes, secrets du domaine, SYSVOL) dans `/var/backups/samba`, lisible par `root` seul. Pour tester une restauration :

```bash
mise run dc:backup-proof   # Nouvelle sauvegarde, restauration à part et preuve
```

La restauration se fait dans un dossier temporaire de `DC01`, supprimé à la fin, sans toucher au domaine en service. Elle vérifie le contenu de l'archive, sans démarrer de second contrôleur : après un vrai sinistre, il faut recréer `DC01`, puis restaurer l'archive avec `samba-tool domain backup restore`.

!!! note "Copie sur BACKUP01"
    Sur `DC01`, les archives ne sont pas chiffrées. `BACKUP01` vient les chercher une heure plus tard et les garde dans son dépôt chiffré ([étape 10](etape-10-backup.md)).

### Ce qui est vérifié automatiquement

`mise run verify dc` (et `mise run proof dc`, enregistrée en [Annexe B](../rapport/annexe-b.md)) contrôle en lecture seule :

- l'état de contrôleur de domaine et la résolution DNS (noms du domaine et noms Internet) ;
- la présence de toutes les unités d'organisation (services, administrateurs, groupes, postes, comptes de service) ;
- l'existence de tous les comptes nominatifs et leur appartenance exacte aux groupes ;
- le contenu strict de `Domain Admins` (uniquement `Administrator` et les comptes `adm-*`) ;
- les enregistrements DNS fixes des machines hors domaine (`FW01`, `OVS`, `ADMIN01`, `SIEM01`, `SUPERVISION01`, `BACKUP01`) ;
- la planification de la sauvegarde, l'intégrité de la dernière archive et son partage réservé à `BACKUP01`.

---

## Sous le capot (détails techniques)

??? info "Machine virtuelle — OpenTofu (`infra/5-dc/tofu/`)"
    - **VM `dc01`** (`dc.tf`, module `infra/modules/debian_vm`) : Debian 13, 2 vCPU, 2 Gio de RAM, disque 20 Gio.
    - **Réseau** : une carte sur `seg-dc` (VLAN 20), IP `10.50.20.10/24`, passerelle `FW01` (`10.50.20.1`). Avant le provisionnement Samba, `DC01` résout les noms via `FW01` (flux F9) ; il utilise ensuite son propre DNS interne.

??? info "Provisionnement Samba AD et annuaire — Ansible (`infra/5-dc/ansible/`)"
    Trois rôles partagés (`infra/ansible/roles/`), puis `samba_backup` (`infra/5-dc/ansible/roles/`), s'enchaînent avant les contrôles :

    ```mermaid
    flowchart LR
        base["1. debian_base<br/>APT HTTPS, SSH par clé,<br/>pare-feu local"]
        samba["2. samba_dc<br/>domaine, DNS, NTP,<br/>politique mots de passe"]
        dir["3. ad_directory<br/>OU, comptes, groupes,<br/>DNS fixes"]
        backup["4. samba_backup<br/>sauvegarde chaque nuit"]
        verify["5. verify<br/>contrôles lecture seule"]

        base --> samba --> dir --> backup --> verify
    ```

    - **Accès Ansible** : via `infra/ssh_config` (zone `ADMIN` → `FW01`, flux **F11**).
    - **`debian_base`** : réglages communs aux serveurs Debian (APT en HTTPS car F10 n'ouvre que 443, SSH par clé, mises à jour automatiques de sécurité, pare-feu local).
    - **`samba_dc`** : provisionne `VINOVERITAS.LOCAL` (NetBIOS `VINOVERITAS`) avec `samba-tool domain provision`, configure le DNS interne Samba avec `FW01` en redirecteur (F9), et synchronise l'heure via `chrony` (source `FW01`, F9) avec signature NTP pour Kerberos (tolérance maximale : 5 minutes).
    - **`ad_directory`** (alimenté par `infra/ansible/group_vars/all.yml`) :
      - crée une OU par service sous `Utilisateurs`, plus `Administrateurs`, `Groupes`, `Postes` et `Services` ;
      - crée chaque compte nominatif (`ad_users`) dans son OU et son groupe `GG_<service>`, avec changement de mot de passe forcé au premier login ;
      - crée un compte `adm-<login>` membre de `Domain Admins` pour chaque informaticien marqué `admin: true` ;
      - crée les groupes `DL_<partage>_RW` et `DL_<partage>_RO` à partir de la matrice `shares` ;
      - applique la politique de mots de passe (12 caractères min., complexité, historique 12, verrouillage après 5 échecs / 15 min, expiration 42 jours) ;
      - active l'audit JSON des authentifications (`auth_json_audit`) et des changements d'annuaire (`dsdb_json_audit`), avec rotation `logrotate`, pour la collecte par `SIEM01` (étape 9) ;
      - publie les enregistrements DNS fixes des machines hors domaine (`fw01`, `ovs`, `admin01`, `siem01`, `supervision01`, `backup01`).
    - **`samba_backup`** : minuterie systemd lançant `samba-tool domain backup offline`, somme SHA-256 par archive, archives de plus de 7 jours supprimées sauf la dernière. Crée aussi le compte `svc-backup` et le partage `Sauvegarde$`, lu par `BACKUP01` (F15).

??? note "Code source et correspondance dans le rapport"
    - Dossier IaC : `infra/5-dc/` (`tofu/dc.tf`, `ansible/dc.yml`, rôle `samba_backup`)
    - Rôles partagés : `infra/ansible/roles/{debian_base,samba_dc,ad_directory,ad_passwords}/`
    - Rapport : [Mission 4 — Active Directory](../rapport/mission-4.md) · [Annexe A](../rapport/annexe-a.md#annexe-ad) · [Annexe B](../rapport/annexe-b.md) · [Annexe C — Comptes](../rapport/annexe-c.md#annexe-comptes)
