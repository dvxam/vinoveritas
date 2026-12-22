# Module OpenTofu `debian_vm`

Module partagé qui crée une VM libvirt prête pour Ansible (étapes 2 à 9, Debian 13 ou Ubuntu 26.04) : disque léger appuyé sur l'image de base de l'étape 1 + ISO `cloud-init` (nom, compte, clé SSH, cartes réseau, interfaces VLAN).

**Documentation générale** : [docs/labo/index.md](../../../docs/labo/index.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/)

## Fichiers

| Fichier | Rôle |
|---|---|
| `main.tf` | Disque qcow2 (*backing file*), disque de données et TPM 2.0 virtuel facultatifs, ISO `cloud-init` et domaine libvirt |
| `variables.tf` | Paramètres : `name`, `vcpu`, `ram`, `disk`, `data_disk`, `tpm`, `video`, `cards`, `vlans`, `pool`, `base_image`, `admin_user`, `ssh_keys` |
| `outputs.tf` | Renvoie `uuid` (identifiant de la VM dans libvirt) |

*Si le disque ou l'ISO `cloud-init` est recréé, la VM est recréée avec lui. La configuration interne revient ensuite aux rôles Ansible de chaque étape.*
