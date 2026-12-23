# Étape 3 — Le pare-feu (FW01)

Crée et configure `FW01` (Debian 13), pare-feu et routeur entre les quatre zones : filtrage `nftables`, DHCP (`Kea`), résolveur DNS (`Unbound`), horloge (`chrony`) et transfert des journaux (`rsyslog`).

**Documentation complète et schémas** : [docs/labo/etape-3-firewall.md](../../docs/labo/etape-3-firewall.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-3-firewall/)

## Contenu du dossier

| Emplacement | Rôle |
|---|---|
| `tofu/fw01.tf` | VM `fw01` (module `debian_vm`), cartes `wan`/`trunk` et 4 interfaces VLAN |
| `ansible/firewall.yml`, `host_vars/fw01.yml` | Playbook, ensembles nommés et règles par flux (`F1`…`F29`) |
| `ansible/roles/firewall/` | Configuration nftables, Kea, Unbound, chrony, rsyslog et contrôles (`verify.yml`) |

## Commandes

```bash
mise run up firewall         # OpenTofu, Ansible, contrôles et preuve
mise run verify firewall     # Contrôles en lecture seule
mise run ssh fw01            # Session SSH sur FW01
mise run firewall:open-f21   # / mise run firewall:close : règle temporaire F21
```
