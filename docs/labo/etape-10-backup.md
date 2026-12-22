# Étape 10 — Les sauvegardes (BACKUP01)

**BACKUP01** garde une copie des fichiers de l'entreprise et de son annuaire, à l'écart du reste du réseau. Il remplace le disque USB branché en permanence, que personne n'avait jamais testé.

Son principe : **c'est lui qui vient chercher les données, et personne ne peut venir chez lui**. Un ransomware qui chiffre `FS01` n'a aucun chemin vers les sauvegardes.

!!! abstract "En bref"
    - **Rôle** : sauvegarde chaque nuit des partages de `FS01` et des archives de l'annuaire de `DC01`, avec **restic**.
    - **Emplacement** : zone `SAUVEGARDE` (VLAN 40, `10.50.40.10`), hors domaine.
    - **Risques traités** : perte des sauvegardes avec la production, suppression de fichiers, vol du disque ([Mission 5 — Serveur de fichiers](../rapport/mission-5.md#m5-dispo)).
    - **Déployer** : `mise run up backup` · **Console** : `mise run backup:web` · **Tester une restauration** : `mise run backup:restore-proof`

## Comment circulent les sauvegardes

```mermaid
flowchart LR
    dc["DC01<br/>archives de l'annuaire<br/>(chaque nuit à 2 h)"]
    fs["FS01<br/>partages des services"]
    bkp["BACKUP01<br/>dépôt restic chiffré<br/>(chaque nuit à 3 h)"]
    admin["ADMIN01"]

    bkp -- "lit en SMB 3 chiffré (F15)" --> dc
    bkp -- "lit en SMB 3 chiffré (F15)" --> fs
    admin -. "SSH, seulement si F22 est ouverte" .-> bkp
```

- **Lecture seule** : `BACKUP01` ne peut rien modifier sur `FS01` ni sur `DC01`.
- **Accès réservé** : le partage caché `Sauvegarde$` n'accepte que le compte `svc-backup`, et seulement depuis `BACKUP01`.
- **Conservation** : 7 sauvegardes quotidiennes, 4 hebdomadaires et 12 mensuelles. Une modification frauduleuse découverte des mois plus tard se retrouve encore.
- **Consultable** : une interface web, **Backrest**, pour parcourir les sauvegardes et restaurer un fichier, sans pouvoir en supprimer.
- **Économe** : restic ne stocke que ce qui a changé.

---

## Déployer et vérifier

**Prérequis** : les étapes 1 à 6 doivent être en place. Sur un labo déployé avant l'ajout de l'étape 10, relancer d'abord `mise run ansible dc`, puis `mise run ansible files` : ils créent le compte `svc-backup` et le partage `Sauvegarde$`.

```bash
mise run up backup   # Ouvre F22, crée BACKUP01, lance la première sauvegarde, vérifie, referme F22
```

`BACKUP01` n'est joignable que si la règle temporaire F22 est ouverte. `up` et `backup:restore-proof` s'en chargent ; pour les autres commandes :

```bash
mise run firewall:open-f22   # Ouvre F22
mise run verify backup       # ou : ansible backup, proof backup, ssh backup01
mise run firewall:close      # Referme F22 (à ne pas oublier)
```

### Ouvrir la console web Backrest

```bash
mise run backup:web
```

Puis ouvrir [http://localhost:9898](http://localhost:9898) *(`Ctrl-C` pour fermer le tunnel)* :

- **Compte** : `admin`
- **Mot de passe** : dans `infra/ansible/secrets/backup-web-password` (affichable avec `mise run passwords`).

Choisir `fs01` ou `dc01`, puis une sauvegarde, pour parcourir ses fichiers et restaurer. La cible doit être dans `/srv/restic/restauration`, le seul dossier où la console peut écrire ; il est vidé au bout d'une semaine.

La console affiche aussi des boutons pour sauvegarder, supprimer ou nettoyer : **ils échouent, c'est voulu**. Elle lit le dépôt sans pouvoir le modifier, et la sauvegarde de 3 h ne dépend pas d'elle.

!!! note "F22 ne reste ouverte que quelques secondes"
    La commande ouvre F22, établit la session SSH, puis referme F22 aussitôt : `FW01` laisse vivre les connexions déjà établies. Le HTTP ne circule que dans ce tunnel chiffré.

### Tester une restauration

```bash
mise run backup:restore-proof
```

Le test crée un fichier témoin dans le partage `Commun`, le sauvegarde, le supprime de `FS01`, puis le restaure et le remet à sa place avec les droits du partage. Il restaure aussi à part la dernière sauvegarde complète de `FS01` et de `DC01`, et vérifie que `svc-backup` ne peut rien écrire. Tout est effacé à la fin.

### Restaurer un vrai fichier

Par la console, ou en ligne de commande sur `BACKUP01` (`mise run ssh backup01`, F22 ouverte) :

```bash
sudo restic-repo snapshots --host fs01                      # Choisir une sauvegarde
sudo restic-repo find --host fs01 "facture*.xlsx"           # Retrouver un fichier
sudo restic-repo restore <id> --target /srv/restic/restauration \
  --include "/mnt/sources/fs01/Comptabilite/facture-12.xlsx"
```

`BACKUP01` ne pouvant pas écrire sur `FS01`, le fichier restauré y retourne par l'administrateur, en SSH. Le recopier dans un fichier créé dans le partage (et non le déplacer) lui donne les droits du partage. Effacer ensuite le contenu de `/srv/restic/restauration`.

!!! danger "La clé du dépôt"
    Sans `infra/ansible/secrets/backup-restic-password`, les sauvegardes sont **illisibles si `BACKUP01` est perdu**. En garder une copie ailleurs, dans un gestionnaire de mots de passe.

### Ce qui est vérifié automatiquement

`mise run verify backup` (et `mise run proof backup`) contrôle :

- l'accès à `FS01` et `DC01` en SMB (F15) et les mises à jour (F17) ;
- le dépôt sur son propre disque, réservé à `root`, comme les secrets ;
- la planification et la réussite de la dernière sauvegarde ;
- une sauvegarde de moins de 26 heures pour chaque machine ;
- l'intégrité du dépôt, son refus d'une mauvaise clé et la validité de la clé de secours ;
- la console : joignable de `BACKUP01` seul, fermée sans mot de passe, incapable de modifier le dépôt.

!!! warning "Ce qui n'est pas encore couvert"
    - **Pas de copie hors site** : un incendie emporterait aussi `BACKUP01`.
    - **Pas d'alerte** : `BACKUP01` n'a encore ni agent Zabbix ni agent Wazuh. Un échec se voit avec `verify`, pas dans une console.
    - **Backrest ne se met pas à jour tout seul** : il n'est pas dans Debian. Sa version et sa somme SHA-256 sont fixées dans le rôle `backrest`.
    - **La clé est aussi sur `BACKUP01`**, qui en a besoin chaque nuit : le chiffrement protège le disque du dépôt et les futures copies, pas la machine entière volée.
    - **`DC01` éteint, `FS01` n'est pas sauvegardé** : il ne peut plus vérifier le compte `svc-backup`. Les sauvegardes déjà faites restent lisibles sans le domaine.

---

## Sous le capot (détails techniques)

??? info "Machine virtuelle — OpenTofu (`infra/10-backup/tofu/`)"
    - **VM `backup01`** (`backup.tf`, module `infra/modules/debian_vm`) : Debian 13, 2 vCPU, 2 Gio de RAM, disque système de 20 Gio et disque de 30 Gio pour le dépôt.
    - **Réseau** : une carte sur `seg-backup` (VLAN 40, créé à l'étape 2), IP `10.50.40.10/24`, passerelle et DNS = `FW01` (`10.50.40.1`, F19) : une restauration ne dépend pas de l'annuaire.

??? info "Sauvegarde restic — Ansible (`infra/10-backup/ansible/`)"
    ```mermaid
    flowchart LR
        base["1. debian_base"]
        disk["2. Disque du dépôt<br/>et secrets"]
        repo["3. Dépôt restic<br/>chiffré"]
        timer["4. Minuterie et<br/>première sauvegarde"]
        web["5. Console<br/>Backrest"]
        verify["6. Contrôles"]

        base --> disk --> repo --> timer --> web --> verify
    ```

    - **Accès Ansible** : F22 n'accepte que `ADMIN01`, donc la chaîne SSH fait un rebond de plus (`ovs → admin01 → backup01`, `infra/ssh_config`). Le pare-feu local de `BACKUP01` applique la même limite.
    - **Compte `svc-backup`** (créé par `samba_backup`, étape 5) : OU `Services`, mot de passe aléatoire sans expiration, refusé à l'ouverture de session sur `CLIENT01`.
    - **Partage `Sauvegarde$`** (étapes 5 et 6) : `read only`, `hosts allow = 10.50.40.10`, chiffrement obligatoire. `force user = root` lit tous les dossiers sans ajouter le compte à leurs ACL.
    - **`restic-backup`** : monte chaque source en lecture seule le temps de la copie, crée une sauvegarde par machine, applique la conservation, puis contrôle le dépôt en relisant 10 % des données. Une source en échec ou vide fait échouer le service, et aucune ancienne sauvegarde n'est alors supprimée.
    - **`restic-repo`** : raccourci vers `restic` avec le bon dépôt et la bonne clé.
    - **`backrest`** : version fixée et contrôlée par SHA-256, téléchargée depuis GitHub (F17), configuration en lecture seule. systemd lui interdit d'écrire dans le dépôt (`ProtectSystem=strict`), de sortir de la machine (`IPAddressDeny=any`) et de lire le mot de passe SMB. Il redémarre après chaque sauvegarde pour l'afficher. Il signale que restic 0.18 (Debian) est plus ancien que la version qu'il recommande (0.20) : parcours et restauration ont été essayés avec cette version.
    - **Droits des fichiers** : les ACL ne sont pas dans la sauvegarde. Elles viennent du code (`shares`) et s'appliquent par héritage aux fichiers remis en place.
    - **Secrets générés** (hors Git, `infra/ansible/secrets/`) : `backup-smb-password`, `backup-restic-password`, `backup-web-password`.

??? note "Code source et correspondance dans le rapport"
    - Dossier IaC : `infra/10-backup/` (`tofu/backup.tf`, `ansible/backup.yml`, rôles `restic_backup` et `backrest`)
    - Rôles partagés : `infra/ansible/roles/{debian_base,ad_passwords,file_server}/`
    - Rapport : [Mission 5 — Disponibilité et restauration](../rapport/mission-5.md#m5-dispo) · [Annexe B — Preuves](../rapport/annexe-b.md) · [Annexe C — Flux](../rapport/annexe-c.md#tab-flux-ouverts)
