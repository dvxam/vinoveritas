# Étape 9 — La détection d'attaques (SIEM01)

Crée et configure `SIEM01` (Debian 13, Wazuh 4.14), qui centralise les journaux du labo et lève des alertes de sécurité, et déploie les agents Wazuh (`FW01` envoie ses journaux par syslog).

**Documentation complète et schémas** : [docs/labo/etape-9-siem.md](../../docs/labo/etape-9-siem.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-9-siem/)

## Contenu du dossier

| Emplacement | Rôle |
|---|---|
| `tofu/siem.tf` | VM `siem01` sur `seg-siem` (`10.50.20.30/24`, module `debian_vm`) |
| `ansible/siem.yml`, `host_vars/siem01.yml` | Playbook et variables de SIEM01 |
| `ansible/roles/wazuh_server/`, `wazuh_agent/` | Serveur Wazuh (décodeurs et règles sur mesure) et agents |

## Commandes

```bash
mise run up siem       # OpenTofu, serveur + agents (hors CLIENT01), contrôles et preuve
mise run siem:client   # Ouvre F21, installe l'agent sur CLIENT01, puis referme F21
mise run siem:web      # Console Wazuh : https://localhost:8444
mise run ssh siem01    # Session SSH sur SIEM01
```
