# Étape 5 — L'annuaire et les comptes (DC01)

Crée et configure `DC01` (Debian 13, Samba AD DC), contrôleur du domaine `vinoveritas.local` : annuaire, comptes nominatifs et `adm-*`, groupes AGDLP, DNS interne, heure du domaine et sauvegarde quotidienne.

**Documentation complète et schémas** : [docs/labo/etape-5-dc.md](../../docs/labo/etape-5-dc.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-5-dc/)

## Contenu du dossier

| Emplacement | Rôle |
|---|---|
| `tofu/dc.tf` | VM `dc01` sur `seg-dc` (`10.50.20.10/24`, module `debian_vm`) |
| `ansible/dc.yml` | Playbook assemblant les rôles partagés `debian_base`, `samba_dc`, `ad_directory`, puis `samba_backup` et `verify` |
| `ansible/roles/samba_backup/` | Sauvegarde quotidienne de l'annuaire et test de restauration isolée |

*(Les comptes `ad_users` et la matrice `shares` sont déclarés dans [`infra/ansible/group_vars/all.yml`](../ansible/group_vars/all.yml).)*

## Commandes

```bash
mise run up dc       # OpenTofu, Ansible, contrôles et preuve
mise run verify dc   # Contrôles en lecture seule
mise run dc:backup-proof   # Sauvegarde, restauration à part et preuve
mise run ssh dc01    # Session SSH sur DC01
```
