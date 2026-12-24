# Étape 11 — Le poste Windows (WIN01)

Crée `WIN01`, une VM **vide** conforme aux exigences de Windows 11 (zone `POSTES`), destinée au projet SIEM. **Windows s'installe à la main**, dans la console Cockpit : cette étape n'a pas de dossier `ansible/`.

**Documentation complète** : [docs/labo/etape-11-windows.md](../../docs/labo/etape-11-windows.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-11-windows/)

## Contenu du dossier

| Emplacement | Rôle |
|---|---|
| `tofu/windows.tf` | VM `win01` sur `seg-cli` (DHCP réservé `10.50.30.110`, module `windows_vm`) |
| `tofu/variables.tf` | Chemin de l'ISO sur l'hôte, téléchargée par l'étape 1 (rôle `images`) |

## Commandes

```bash
mise run ansible host       # Télécharge l'ISO sur l'hôte
mise run ansible firewall   # Réservation DHCP de WIN01 sur FW01
mise run plan windows       # Ne doit que créer des ressources
mise run apply windows      # Crée la VM, puis installer Windows dans Cockpit
```

`ansible`, `verify`, `proof` et `up` n'existent pas pour cette étape, et `mise run lab:up` ne la lance pas.
