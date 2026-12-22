# Étape 7 — Le poste collaborateur (CLIENT01)

Crée et configure `CLIENT01` (Ubuntu Desktop 26.04 LTS, zone `POSTES`), joint au domaine `vinoveritas.local` via `realmd`/`SSSD`, sans droits d'administration pour les collaborateurs.

**Documentation complète et schémas** : [docs/labo/etape-7-client.md](../../docs/labo/etape-7-client.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-7-client/)

## Contenu du dossier

| Emplacement | Rôle |
|---|---|
| `tofu/client.tf` | VM `client01` sur `seg-cli` (DHCP réservé `10.50.30.100`, module `debian_vm`) |
| `ansible/client.yml` | Playbook de configuration et contrôles (requiert la règle F21 ouverte) |
| `ansible/roles/client/` | Bureau Ubuntu, jonction au domaine, refus des comptes `adm-*`, retrait de `sudo`, `ufw` et `verify.yml` |

## Commandes

```bash
mise run up client           # Ouvre F21, déploie, prouve puis referme F21 automatiquement
mise run firewall:open-f21   # Avant un appel manuel (verify client, ssh client01)
mise run firewall:close      # Referme F21 après l'intervention
```
