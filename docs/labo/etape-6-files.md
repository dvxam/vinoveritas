# Étape 6 — Le serveur de fichiers (FS01)

**FS01** remplace l'ancien NAS ouvert à tous par un serveur de fichiers cloisonné par service (Samba, membre du domaine `vinoveritas.local`).

Chaque collaborateur ne voit que les dossiers auxquels son service a droit, tous les échanges réseau sont **chiffrés** (SMB 3), et les accès aux dossiers sensibles (RH, Comptabilité, Commercial) sont enregistrés dans les journaux.

!!! abstract "En bref"
    - **Rôle** : stockage centralisé par service, contrôle d'accès par groupes, chiffrement en transit, audit des accès et interface de contrôle Cockpit.
    - **Emplacement** : zone `SERVEURS` (VLAN 20, `10.50.20.20`).
    - **Risques traités** : accès non autorisé aux salaires, tarifs et RIB fournisseurs, écoute sur le réseau ([Mission 5 — Serveur de fichiers](../rapport/mission-5.md#m5-droits)).
    - **Déployer** : `mise run up files` · **Vérifier** : `mise run verify files` · **Interface web** : `mise run files:web`

## Comment l'accès à un dossier est contrôlé

```mermaid
flowchart LR
    poste["Poste collaborateur"]
    smb["FS01 · Samba<br/>Chiffrement SMB 3 obligatoire"]
    droit{"Membre du groupe<br/>autorisé sur le partage ?"}
    ok["Accès accordé<br/>(lecture ou écriture)"]
    ko["Refusé et invisible"]

    poste --> smb --> droit
    droit -- "oui" --> ok
    droit -- "non" --> ko
```

La liste complète des partages et des droits par service figure dans la page [Au quotidien chez Vino Veritas](../quotidien.md#2-claire-et-marc-accedent-a-leurs-dossiers-sur-le-serveur-de-fichiers) et dans la [Mission 5 du rapport](../rapport/mission-5.md#m5-droits).

## Déployer et utiliser

**Prérequis** : `DC01` (étape 5) doit être en place (la jonction au domaine lit le mot de passe d'`Administrator` dans `infra/ansible/secrets/`).

```bash
mise run up files       # Crée FS01, rejoint le domaine, pose les partages et la preuve
mise run ssh fs01       # Ouvre une session SSH sur FS01 (équivalent : mise run ssh files)
```

Pour lancer OpenTofu ou Ansible séparément, ou oublier la clé SSH après recréation :

```bash
mise run apply files
mise run ansible files
mise run forget-key fs01
```

### Consulter les fichiers et les droits dans le navigateur (Cockpit)

`FS01` dispose de sa propre interface **Cockpit** (en écoute locale uniquement, accessible par un tunnel SSH sans ouvrir aucun nouveau port sur le pare-feu).

Donner **une seule fois** un mot de passe local au compte `debian` (SSH reste par clé) :

```bash
mise run ssh fs01 sudo passwd debian
```

Puis ouvrir le tunnel et visiter [https://localhost:9092](https://localhost:9092) *(certificat auto-signé, compte `debian`, accès administrateur activé ; `Ctrl-C` pour fermer)* :

```bash
mise run files:web
```

| Page Cockpit | Ce qu'elle affiche |
|---|---|
| **Navigateur de fichiers** (`cockpit-files`) | Contenu des partages dans `/srv/partages` |
| **Droits des partages** (`share_rights`) | Pour chaque collaborateur et chaque dossier : écriture, lecture ou aucun accès, et le groupe qui donne ce droit |

La page *Droits des partages* est en lecture seule : elle interroge directement ce que `FS01` applique réellement (configuration Samba, ACL réelles des dossiers et groupes sur `DC01`).

!!! note "Bon à savoir sur Cockpit"
    - **Outil d'administration uniquement** : Cockpit contourne Samba (un administrateur y voit tout sans apparaître dans le journal d'audit Samba). Les droits se modifient dans `shares` (`infra/ansible/group_vars/all.yml`).
    - Les tunnels vers l'hôte (`localhost:9090`) et vers `FS01` (`localhost:9092`) partagent le cookie de `localhost` : se connecter à l'un peut déconnecter l'autre dans le même navigateur.

### Ce qui est vérifié automatiquement

`mise run verify files` (et `mise run proof files`, enregistrée en [Annexe B](../rapport/annexe-b.md)) contrôle en lecture seule :

- la jonction au domaine `vinoveritas.local` ;
- chaque partage, ses groupes autorisés, ses ACL et la conformité exacte des droits de chaque collaborateur face à la matrice ;
- l'obligation de chiffrement SMB 3, la désactivation de SMB 1 et l'activation de l'audit ;
- l'écoute de Cockpit strictement sur `127.0.0.1`.

---

## Sous le capot (détails techniques)

??? info "Machine virtuelle — OpenTofu (`infra/6-files/tofu/`)"
    - **VM `fs01`** (`fs.tf`, module `infra/modules/debian_vm`) : Debian 13, 2 vCPU, 2 Gio de RAM, disque 20 Gio.
    - **Réseau** : une seule carte sur `seg-fs` (VLAN 20), IP `10.50.20.20/24`, passerelle `FW01` (`10.50.20.1`), DNS = `DC01` (`10.50.20.10`).

??? info "Jonction, partages, ACL et Cockpit — Ansible (`infra/6-files/ansible/`)"
    Quatre rôles s'enchaînent : `debian_base`, `file_server` et `cockpit` (partagés dans `infra/ansible/roles/`), puis `share_rights` (`infra/6-files/ansible/roles/`).

    ```mermaid
    flowchart LR
        heure["1. Prend l'heure<br/>de DC01"]
        join["2. Rejoint le domaine<br/>(net ads join + winbind)"]
        dirs["3. Crée un dossier<br/>par entrée de shares"]
        acl["4. Pose les ACL POSIX<br/>et droits Samba"]
        verify["5. Contrôles<br/>lecture seule"]

        heure --> join --> dirs --> acl --> verify
    ```

    - **Accès Ansible et tunnel** : via `infra/ssh_config` (flux **F11** déjà ouvert depuis la zone `ADMIN`).
    - **Partages et ACL** : un partage par entrée de `shares` (`infra/ansible/group_vars/all.yml`) dans `/srv/partages` (racine réservée aux administrateurs), limité aux groupes `DL_<partage>_RW` et `DL_<partage>_RO`, avec ACL POSIX et ACL par défaut héritées, plus masquage des partages inaccessibles (*access-based share enumeration*).
    - **Chiffrement et audit** : chiffrement SMB 3 obligatoire, SMB 1 désactivé ; module `full_audit` de Samba journalisant les opérations sur les partages sensibles vers syslog (pour collecte par `SIEM01`, mission 7).
    - **Cockpit** : `cockpit` provient de Debian stable (mises à jour automatiques de sécurité) ; `cockpit-files` provient des backports Debian (non couvert par les mises à jour automatiques). La page `share_rights` inspecte la racine de chaque partage (d'éventuelles ACL manuelles posées sur un sous-dossier n'y apparaissent pas).
    - **Points encore ouverts** : chiffrement au repos, clichés et quotas (traités dans la [Mission 5 du rapport](../rapport/mission-5.md)).

??? note "Code source et correspondance dans le rapport"
    - Dossier IaC : `infra/6-files/` (`tofu/fs.tf`, `ansible/files.yml`, rôle `share_rights`)
    - Rôles partagés : `infra/ansible/roles/{debian_base,file_server,cockpit}/`
    - Rapport : [Mission 5 — Serveur de fichiers](../rapport/mission-5.md) · [Annexe A](../rapport/annexe-a.md) · [Annexe B](../rapport/annexe-b.md)
