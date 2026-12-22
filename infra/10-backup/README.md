# Étape 10 — Les sauvegardes (BACKUP01)

Crée et configure `BACKUP01` (Debian 13, restic, hors domaine), qui vient chercher chaque nuit les partages de `FS01` et les archives de l'annuaire de `DC01`, et les range dans un dépôt chiffré.

**Documentation complète et schémas** : [docs/labo/etape-10-backup.md](../../docs/labo/etape-10-backup.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-10-backup/)

## Contenu du dossier

| Emplacement | Rôle |
|---|---|
| `tofu/backup.tf` | VM `backup01` sur `seg-backup` (`10.50.40.10/24`, module `debian_vm`), avec un disque pour le dépôt |
| `ansible/backup.yml` | Playbook assemblant `debian_base`, `restic_backup` et `backrest`, contrôles et test de restauration |
| `ansible/roles/restic_backup/` | Dépôt restic, sauvegarde chaque nuit, conservation, contrôles |
| `ansible/roles/backrest/` | Console web Backrest, en lecture seule sur le dépôt |

*(Le compte `svc-backup` et le partage `Sauvegarde$` sont créés par les étapes 5 et 6.)*

## Commandes

```bash
mise run up backup              # Ouvre F22, OpenTofu, Ansible, contrôles et preuve, referme F22
mise run backup:restore-proof   # Perte d'un fichier sur FS01, restauration et preuve
mise run backup:web             # Console Backrest : http://localhost:9898
mise run firewall:open-f22      # Avant ssh, ansible, verify ou proof ; puis firewall:close
mise run ssh backup01           # Session SSH sur BACKUP01 (F22 ouverte)
```
