# Étape 4 — Le poste d'administration (ADMIN01)

Crée et configure `ADMIN01` (Debian 13, hors domaine, zone `ADMIN`), le poste dédié à l'administration des autres machines du labo.

**Documentation complète et schémas** : [docs/labo/etape-4-admin.md](../../docs/labo/etape-4-admin.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-4-admin/)

## Contenu du dossier

| Emplacement | Rôle |
|---|---|
| `tofu/admin.tf` | VM `admin01` sur `seg-admin` (`10.50.10.10/24`, module `debian_vm`) |
| `ansible/admin.yml` | Playbook de configuration et contrôles |
| `ansible/roles/admin01/` | APT en HTTPS, outils d'administration, durcissement SSH et `verify.yml` |

## Commandes

```bash
mise run up admin       # OpenTofu, Ansible, contrôles et preuve
mise run verify admin   # Contrôles en lecture seule
mise run ssh admin01    # Session SSH sur ADMIN01
```
