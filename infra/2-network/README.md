# Étape 2 — Le réseau et le commutateur (OVS)

Crée dans libvirt le réseau `nat`, les huit segments isolés, le pool de disques `lab` et la VM Open vSwitch (`ovs`) qui sépare les quatre VLAN (10 à 40).

**Documentation complète et schémas** : [docs/labo/etape-2-network.md](../../docs/labo/etape-2-network.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-2-network/)

## Contenu du dossier

| Emplacement | Rôle |
|---|---|
| `tofu/network.tf`, `pool.tf`, `ovs.tf` | Réseau `nat`, 8 segments isolés, pool `lab` et VM `ovs` |
| `ansible/network.yml`, `host_vars/ovs.yml` | Playbook et table des ports / VLAN |
| `ansible/roles/ovs/`, `networks/` | Configuration du pont `br0` et contrôles des réseaux libvirt |

## Commandes

```bash
mise run up network       # OpenTofu, Ansible, contrôles et preuve
mise run verify network   # Contrôles en lecture seule
mise run ssh ovs          # Session SSH sur la VM OVS
```
