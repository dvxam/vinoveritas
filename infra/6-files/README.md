# Étape 6 — Le serveur de fichiers (FS01)

Crée et configure `FS01` (Debian 13, Samba membre du domaine `vinoveritas.local`) : partages par service, ACL POSIX, volume chiffré LUKS2, chiffrement SMB 3 obligatoire, audit des accès et interface Cockpit.

**Documentation complète et schémas** : [docs/labo/etape-6-files.md](../../docs/labo/etape-6-files.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-6-files/)

## Contenu du dossier

| Emplacement | Rôle |
|---|---|
| `tofu/fs.tf` | VM `fs01` sur `seg-fs` (`10.50.20.20/24`, module `debian_vm`), avec un disque de données et un TPM 2.0 virtuel |
| `ansible/files.yml` | Playbook assemblant `debian_base`, `data_encryption`, `file_server`, `cockpit` et `share_rights` |
| `../ansible/roles/data_encryption/` | Volume LUKS2 des partages, déverrouillé par le TPM, avec une clé de secours |
| `ansible/roles/share_rights/` | Page Cockpit en lecture seule affichant les droits effectifs par utilisateur |
| `samples/` | Documents fictifs de chaque service, ajoutés aux partages par `ansible/samples.yml` |

*(La matrice des partages `shares` est déclarée dans [`infra/ansible/group_vars/all.yml`](../ansible/group_vars/all.yml).)*

## Commandes

```bash
mise run up files       # OpenTofu, Ansible, contrôles et preuve
mise run verify files   # Contrôles en lecture seule
mise run files:samples  # Ajoute des documents fictifs aux partages
mise run files:web      # Cockpit (fichiers et droits) : https://localhost:9092
mise run ssh fs01       # Session SSH sur FS01
```
