# Étape 1 — L'hôte cloud (GCP)

Provisionne la VM hôte `lab-vm-host` sur Google Cloud (sans adresse publique, accès SSH via IAP) et y installe KVM/libvirt, les images de base (Debian 13, Ubuntu 26.04, ISO de Windows 11) et Cockpit.

**Documentation complète et schémas** : [docs/labo/etape-1-host.md](../../docs/labo/etape-1-host.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-1-host/)

## Contenu du dossier

| Emplacement | Rôle |
|---|---|
| `tofu/apis.tf`, `network.tf`, `host.tf` | APIs GCP, VPC, Cloud NAT, règle IAP et VM `lab-vm-host` |
| `ansible/host.yml` | Playbook de configuration et contrôles (`verify`) |
| `ansible/roles/libvirt/`, `images/`, `idle_shutdown/` | Hyperviseur KVM/libvirt, téléchargement des images de base et arrêt automatique après 60 min sans SSH *(+ rôle partagé `cockpit`)* |

## Commandes

```bash
mise run up host       # OpenTofu, Ansible, contrôles et preuve
mise run verify host   # Contrôles en lecture seule
mise run cockpit       # Interface web : https://localhost:9090
mise run start         # / mise run stop : démarre ou arrête la VM hôte
mise run idle:off      # / mise run idle:on : suspend ou rétablit l'arrêt automatique
```
