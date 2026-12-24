# Module OpenTofu `windows_vm`

Module qui crée une VM libvirt **vide**, conforme aux exigences de Windows 11, avec l'ISO d'installation attachée (étape 11). Windows s'installe ensuite **à la main**, dans la console Cockpit.

**Documentation** : [docs/labo/etape-11-windows.md](../../../docs/labo/etape-11-windows.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-11-windows/)

## Fichiers

| Fichier | Rôle |
|---|---|
| `main.tf` | Disque qcow2 vide et domaine libvirt : UEFI avec Secure Boot, TPM 2.0 virtuel, disque SATA, carte `e1000e`, tablette USB |
| `variables.tf` | Paramètres : `name`, `vcpu`, `ram`, `disk`, `network`, `mac`, `pool`, `windows_iso`, `time_zone` |
| `outputs.tf` | Renvoie `uuid` (identifiant de la VM dans libvirt) |

*Le disque est protégé par `prevent_destroy` : une fois Windows installé à la main, le code ne sait plus le reconstruire. OpenTofu refuse donc tout plan qui le détruirait.*
