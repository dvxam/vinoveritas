# Mots de passe et accès aux machines

Cette page indique **où trouver les mots de passe** et quel compte utiliser sur chaque machine.

Deux règles suffisent dans la plupart des cas :

- **Administrer une machine** : SSH par clé, sans mot de passe, puis `sudo` sans mot de passe.
- **Agir comme un utilisateur du domaine** (session sur CLIENT01, partages de FS01) : le mot de passe initial se déduit du login, `Sophie.Morel-2026` pour `sophie.morel`.

Pour tout afficher d'un coup, sur le poste qui a lancé Ansible :

```bash
mise run passwords
```

La commande lit `infra/ansible/` sans se connecter au labo : elle donne les mots de passe **initiaux** des comptes du domaine, pas ceux choisis ensuite. Ils s'affichent en clair : pas de capture d'écran.

## Par machine

| Machine | Compte d'administration | Mot de passe | Commande d'accès |
|---|---|---|---|
| Hôte `lab-vm-host` | `debian` | Aucun en SSH ; pour **Cockpit**, celui choisi avec `passwd` | `mise run ssh` |
| OVS | `debian` | Aucun (verrouillé) | `mise run network:ssh` |
| FW01 | `debian` | Aucun (verrouillé) | `mise run firewall:ssh` |
| ADMIN01 | `debian` | Aucun (verrouillé) | `mise run admin:ssh` |
| DC01 | `debian` | Aucun (verrouillé) ; annuaire : `Administrator` | `mise run dc:ssh` |
| FS01 | `debian` | Aucun en SSH ; pour **Cockpit**, celui choisi avec `passwd` ; partages : comptes du domaine | `mise run files:ssh` |
| SUPERVISION01 | `debian` | Aucun (verrouillé) ; console Zabbix : `Admin` | `mise run supervision:ssh` |
| SIEM01 | `debian` | Aucun (verrouillé) ; console Wazuh : `admin` | `mise run siem:ssh` |
| CLIENT01 | `ubuntu` | Aucun ; session graphique : comptes du domaine | `mise run client:ssh` (F21 ouverte) |

BACKUP01 n'est pas encore déployé.

## Comptes du domaine

| Compte | Mot de passe |
|---|---|
| Utilisateur : `sophie.morel` | Initial : `Sophie.Morel-2026` |
| Administration, service Informatique : `adm-lea.girard` | Initial : `Adm-Lea.Girard-2026` |
| `Administrator`, administrateur du domaine | Aléatoire, dans `infra/ansible/secrets/ad-administrator-password` |

La règle : le login avec une majuscule au début de chaque mot, puis `-2026` (`ad_initial_password_suffix`). La politique du domaine refuse le login seul : il faut 12 caractères au moins, et trois types de caractères. La liste des comptes est dans `ad_users` (`infra/ansible/group_vars/all.yml`).

Le mot de passe d'`Administrator` est créé au premier lancement de l'étape 5, sur le poste qui lance Ansible, et ignoré par Git. Depuis la racine du dépôt :

```bash
# L'afficher (le fichier n'a pas de retour à la ligne final)
cat infra/ansible/secrets/ad-administrator-password; echo

# Ou le copier sans l'afficher (macOS)
pbcopy < infra/ansible/secrets/ad-administrator-password
```

!!! danger "Pour la maquette seulement"
    Ces mots de passe se devinent, et la règle est publique. Tant qu'un compte n'a pas servi, n'importe qui dans le labo peut le prendre, y compris un compte `adm-`, administrateur du domaine.

!!! warning "Mot de passe initial seulement"
    Un compte d'utilisateur doit changer son mot de passe à la **première connexion**. Ensuite, le nouveau mot de passe n'est connu que de la personne qui l'a choisi. S'il est perdu, il faut le [réinitialiser](#reinitialiser-un-mot-de-passe).

### Où les utiliser

- **CLIENT01** : ouvrir la session avec le nom court (`sophie.morel`). `Administrator` et les comptes `adm-` y sont refusés (mesure 7).
- **FS01** : partages `\\fs01\<partage>`, selon la matrice des droits de la mission 5.
- **`Administrator`** : utilisé par Ansible pour joindre FS01 et CLIENT01 au domaine.

## Console Zabbix

Ouvrir la console avec `mise run supervision:web`, puis `https://localhost:8443`. Le compte est `Admin` ; son mot de passe, aléatoire, est créé au premier lancement de l'étape 8 :

```bash
cat infra/ansible/secrets/zabbix-admin-password; echo
```

Si ce mot de passe est changé dans la console, écrire le même dans le fichier : Ansible s'en sert à chaque lancement de l'étape 8.

## Console Wazuh

Ouvrir la console avec `mise run siem:web`, puis `https://localhost:8444`. Le compte est `admin` ; son mot de passe, aléatoire, est créé au premier lancement de l'étape 9 :

```bash
cat infra/ansible/secrets/wazuh-admin-password; echo
```

Le secret d'enrôlement des agents est stocké à côté dans `infra/ansible/secrets/wazuh-enrollment-password`. Si le mot de passe d'`admin` est changé à la main, écrire le même dans le fichier : Ansible le vérifie à chaque lancement de l'étape 9.

## Cockpit

Cockpit demande le mot de passe du compte `debian` de l'**hôte**. Il est choisi à la main et n'est enregistré nulle part dans le dépôt. Pour le définir, ou le remplacer s'il est oublié :

```bash
mise run ssh sudo passwd debian
```

Celui de **FS01** (`mise run files:web`) suit la même règle, avec son propre mot de passe :

```bash
mise run files:ssh sudo passwd debian
```

## Console d'une VM

Sans mot de passe local, la console de Cockpit affiche une invite de connexion inutilisable avec `debian` ou `ubuntu`. Pour s'en servir, par exemple avant une modification du réseau, donner un mot de passe temporaire au compte tant que SSH répond, puis le verrouiller de nouveau :

```bash
# Dans la VM, après « mise run firewall:ssh » par exemple
sudo passwd debian      # avant l'intervention
sudo passwd -l debian   # après
```

SSH refuse les mots de passe dans tous les cas sur les VM Debian.

## Réinitialiser un mot de passe

Sur DC01 (`mise run dc:ssh`). Sans mot de passe dans la commande, `samba-tool` le demande, ce qui évite de le laisser dans l'historique :

```bash
# Nouveau mot de passe provisoire, à changer à la prochaine connexion
sudo samba-tool user setpassword sophie.morel --must-change-at-next-login

# Compte verrouillé après 5 échecs (sinon, attendre 15 minutes)
sudo samba-tool user unlock sophie.morel
```

Le mot de passe doit respecter la politique du domaine : 12 caractères au moins, complexité exigée, 12 derniers mots de passe refusés. Il expire au bout de 42 jours.

!!! danger "`Administrator` : garder le fichier à jour"
    Ansible lit `ad-administrator-password` à chaque lancement des étapes 5 à 7. Après `samba-tool user setpassword Administrator`, écrire le même mot de passe dans ce fichier, sans retour à la ligne final.

    Si le fichier est supprimé alors que le domaine existe, Ansible en génère un nouveau **qui ne correspond pas** au mot de passe du domaine : réinitialiser alors `Administrator` avec la valeur du nouveau fichier.

## Sauvegarder les secrets

`infra/ansible/secrets/` n'existe que sur le poste qui a lancé Ansible. Garder une copie du mot de passe d'`Administrator` et des fichiers `zabbix-*` et `wazuh-*` dans un gestionnaire de mots de passe ; ne jamais les envoyer dans Git, un message ou une capture d'écran du rapport.
