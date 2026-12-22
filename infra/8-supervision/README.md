# Étape 8 — La supervision (SUPERVISION01)

Crée et configure `SUPERVISION01` (Debian 13, Zabbix 7.0 LTS) et déploie des agents actifs chiffrés par clé PSK sur toutes les machines du labo pour surveiller leur disponibilité.

**Documentation complète et schémas** : [docs/labo/etape-8-supervision.md](../../docs/labo/etape-8-supervision.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-8-supervision/)

## Contenu du dossier

| Emplacement | Rôle |
|---|---|
| `tofu/supervision.tf` | VM `supervision01` sur `seg-supervision` (`10.50.20.40/24`, module `debian_vm`) |
| `ansible/supervision.yml`, `host_vars/supervision01.yml` | Playbook et table `zabbix_server_hosts` des services/ports surveillés |
| `ansible/roles/zabbix_server/`, `zabbix_agent/` | Serveur Zabbix (PostgreSQL + Apache HTTPS) et agents actifs PSK |

## Commandes

```bash
mise run up supervision       # OpenTofu, serveur + agents (hors CLIENT01), contrôles et preuve
mise run supervision:client   # Ouvre F21, installe l'agent sur CLIENT01, puis referme F21
mise run supervision:web      # Console Zabbix : https://localhost:8443
mise run ssh supervision01    # Session SSH sur SUPERVISION01
```
