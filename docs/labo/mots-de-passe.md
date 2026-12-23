# Mots de passe et accès aux machines

Cette page indique **quel compte utiliser sur chaque machine** et **où trouver les mots de passe** de la maquette.

Deux règles couvrent presque tous les usages :

- **Administrer une machine en SSH** : connexion par clé sans mot de passe (`mise run ssh <machine>`), puis `sudo` sans mot de passe.
- **Agir comme un collaborateur du domaine** (session sur `CLIENT01`, partages de `FS01`) : le mot de passe initial se déduit du login, par exemple `Sophie.Morel-2026` pour `sophie.morel`.

Pour tout afficher d'un seul coup depuis le poste qui a lancé Ansible (lecture locale, sans connexion au labo) :

```bash
mise run passwords
```

*(Les mots de passe s'affichent en clair : ne jamais faire de capture d'écran de cette sortie. La commande affiche les mots de passe **initiaux** des utilisateurs, pas ceux qu'ils ont choisis ensuite.)*

---

## Accès par machine

| Machine | Compte d'administration | Mot de passe | Commande d'accès |
|---|---|---|---|
| Hôte `lab-vm-host` | `debian` | Aucun en SSH ; pour **Cockpit**, celui défini par `passwd` | `mise run ssh` |
| `OVS` | `debian` | Aucun (verrouillé) | `mise run ssh ovs` |
| `FW01` | `debian` | Aucun (verrouillé) | `mise run ssh fw01` |
| `ADMIN01` | `debian` | Aucun (verrouillé) | `mise run ssh admin01` |
| `DC01` | `debian` | Aucun (verrouillé) ; annuaire : `Administrator` | `mise run ssh dc01` |
| `FS01` | `debian` | Aucun en SSH ; pour **Cockpit**, celui défini par `passwd` ; partages : comptes du domaine | `mise run ssh fs01` |
| `SUPERVISION01` | `debian` | Aucun (verrouillé) ; console Zabbix : `Admin` | `mise run ssh supervision01` |
| `SIEM01` | `debian` | Aucun (verrouillé) ; console Wazuh : `admin` | `mise run ssh siem01` |
| `CLIENT01` | `ubuntu` | Aucun ; session graphique : comptes du domaine | `mise run ssh client01` *(F21 ouverte)* |
| `BACKUP01` | `debian` | Aucun (verrouillé) ; console Backrest : `admin` | `mise run ssh backup01` *(F22 ouverte)* |
| `PORTAIL01` | `debian` | Aucun (verrouillé) | `mise run ssh portail01` |
| `NEXTCLOUD01` | `debian` | Aucun (verrouillé) ; Nextcloud : comptes du service Commercial et code TOTP | `mise run ssh nextcloud01` |
| `IA01` | `debian` | Aucun (verrouillé) ; assistant : comptes du domaine, ou `admin@vinoveritas.local` pour l'administrer | `mise run ssh ia01` |

---

## Comptes du domaine (`vinoveritas.local`)

| Type de compte | Exemple | Mot de passe |
|---|---|---|
| Collaborateur | `sophie.morel` | Initial : `Sophie.Morel-2026` |
| Administrateur IT | `adm-lea.girard` | Initial : `Adm-Lea.Girard-2026` |
| Administrateur du domaine | `Administrator` | Aléatoire, dans `infra/ansible/secrets/ad-administrator-password` |
| Compte de service des sauvegardes | `svc-backup` | Aléatoire, dans `infra/ansible/secrets/backup-smb-password` (utilisé par `BACKUP01` seul) |
| Compte de service de Nextcloud | `svc-nextcloud` | Aléatoire, dans `infra/ansible/secrets/nextcloud-ldap-password` (utilisé par `NEXTCLOUD01` seul) |
| Compte de service de l'assistant | `svc-ia` | Aléatoire, dans `infra/ansible/secrets/ia-ad-password` (utilisé par `IA01` seul) |

**Règle des mots de passe initiaux** : le login avec une majuscule à chaque mot, suivi de `-2026` (`ad_initial_password_suffix`). La liste des comptes est dans `ad_users` (`infra/ansible/group_vars/all.yml`).

- **Sur `CLIENT01`** : ouvrir la session avec le nom court (`sophie.morel`). `Administrator` et les comptes `adm-*` y sont refusés.
- **Sur `FS01`** : ouvrir les partages `\\fs01\<partage>` selon la matrice des droits.

!!! danger "Pour la maquette uniquement"
    Les mots de passe initiaux suivent une règle publique et se devinent : tant qu'un compte n'a pas été ouvert une première fois, n'importe qui dans le labo peut le prendre, y compris un compte `adm-*`.

!!! warning "Changement obligatoire à la première connexion"
    Chaque collaborateur doit changer son mot de passe dès sa première ouverture de session. S'il est oublié ensuite, il faut le réinitialiser (voir plus bas).

---

## Interfaces web (Zabbix, Wazuh, Backrest et Cockpit)

### Console Zabbix

```bash
mise run supervision:web   # Ouvre https://localhost:8443
```

Compte **`Admin`**, mot de passe aléatoire généré au premier lancement de l'étape 8 dans `infra/ansible/secrets/zabbix-admin-password` :

```bash
cat infra/ansible/secrets/zabbix-admin-password; echo
```

Si ce mot de passe est changé depuis l'interface Zabbix, reporter exactement la même valeur dans ce fichier (Ansible l'utilise à chaque passage de l'étape 8).

### Console Wazuh

```bash
mise run siem:web   # Ouvre https://localhost:8444
```

Compte **`admin`**, mot de passe aléatoire généré au premier lancement de l'étape 9 dans `infra/ansible/secrets/wazuh-admin-password` :

```bash
cat infra/ansible/secrets/wazuh-admin-password; echo
```

Le secret d'enrôlement des agents est stocké à côté dans `infra/ansible/secrets/wazuh-enrollment-password`. Si le mot de passe d'`admin` est changé dans la console, reporter la même valeur dans ce fichier (Ansible le vérifie à chaque passage de l'étape 9).

### Console Backrest (sauvegardes)

```bash
mise run backup:web   # Ouvre http://localhost:9898
```

Compte **`admin`**, mot de passe aléatoire généré au premier lancement de l'étape 10 dans `infra/ansible/secrets/backup-web-password`. Il ne se change pas dans la console : modifier ce fichier, puis relancer `mise run up backup`.

### Cockpit (hôte et FS01)

Cockpit utilise le mot de passe local du compte `debian`, défini manuellement (jamais stocké dans le dépôt) :

```bash
# Hôte (mise run cockpit -> https://localhost:9090)
mise run ssh host sudo passwd debian

# FS01 (mise run files:web -> https://localhost:9092)
mise run ssh fs01 sudo passwd debian
```

---

## Procédures avancées (dépannage et secrets)

??? info "Lire ou copier le mot de passe d'Administrator"
    Créé automatiquement au premier lancement de l'étape 5 dans `infra/ansible/secrets/ad-administrator-password` (hors Git) et utilisé par Ansible pour joindre `FS01` et `CLIENT01`.

    ```bash
    # L'afficher (le fichier n'a pas de retour à la ligne final)
    cat infra/ansible/secrets/ad-administrator-password; echo

    # Le copier dans le presse-papiers sans l'afficher (macOS)
    pbcopy < infra/ansible/secrets/ad-administrator-password
    ```

    !!! danger "Garder le fichier synchronisé avec DC01"
        Si vous modifiez le mot de passe d'`Administrator` avec `samba-tool`, reportez la nouvelle valeur dans `infra/ansible/secrets/ad-administrator-password` sans retour à la ligne final. Si le fichier est supprimé alors que le domaine existe déjà, Ansible en génère un nouveau qui ne correspondra plus à `DC01`.

??? info "Réinitialiser ou déverrouiller un compte utilisateur sur DC01"
    Connectez-vous à `DC01` (`mise run ssh dc01`). Sans mot de passe sur la ligne de commande, `samba-tool` le demande de manière interactive (évite l'historique shell) :

    ```bash
    # Nouveau mot de passe provisoire, à changer à la prochaine connexion
    sudo samba-tool user setpassword sophie.morel --must-change-at-next-login

    # Déverrouiller un compte bloqué après 5 échecs (sinon attendre 15 minutes)
    sudo samba-tool user unlock sophie.morel
    ```

    Politique du domaine : 12 caractères minimum, 3 types de caractères, 12 derniers mots de passe refusés, expiration après 42 jours.

??? info "Utiliser la console graphique d'une VM en secours"
    Sans mot de passe local, la console de Cockpit affiche une invite de connexion inutilisable avec `debian` ou `ubuntu`. Avant une modification réseau risquée, posez un mot de passe temporaire tant que SSH répond, puis reverrouillez-le ensuite :

    ```bash
    # Exemple sur FW01 (après « mise run ssh fw01 »)
    sudo passwd debian      # avant l'intervention
    sudo passwd -l debian   # après l'intervention
    ```

    SSH refuse de toute façon la connexion par mot de passe sur toutes les VM Debian.

??? info "Sauvegarder le dossier `infra/ansible/secrets/`"
    `infra/ansible/secrets/` n'existe que sur le poste qui exécute Ansible (ignoré par Git). Conserver une sauvegarde de `ad-administrator-password`, de `fs01-luks-recovery-key` et `ia01-luks-recovery-key` (clés de secours des volumes chiffrés de `FS01` et `IA01`), de `backup-restic-password` (sans elle, les sauvegardes sont illisibles si `BACKUP01` est perdu) et des fichiers `zabbix-*` et `wazuh-*` dans un gestionnaire de mots de passe ; ne jamais les committer ni les partager dans une capture d'écran.
