# Module `debian_vm`

Ce module OpenTofu fabrique une VM prête à l'emploi. Toutes les VM du labo l'utilisent, de l'étape 2 à l'étape 9. Il sert aussi pour Ubuntu (CLIENT01), malgré son nom : seule l'image de base change.

## Ce qu'il crée

```mermaid
flowchart LR
    base[("Image cloud<br/>Debian ou Ubuntu<br/>(étape 1)")]

    subgraph module["Module debian_vm"]
        disk["Disque système<br/>n'enregistre que les écritures"]
        init["ISO cloud-init<br/>nom, compte, clé SSH, réseau"]
        vm["VM libvirt"]
    end

    ansible["Ansible<br/>prend la suite en SSH"]

    base -- "sert de base" --> disk
    disk --> vm
    init -- "lu au premier démarrage" --> vm
    vm --> ansible
```

Si le disque ou l'ISO est recréé, la VM l'est aussi.

## Ce qu'on lui donne

| Variable | Contenu |
|---|---|
| `name` | Nom de la VM et de la machine |
| `vcpu`, `ram`, `disk` | Taille : processeurs, mémoire en Mio, disque en Gio |
| `video` | Modèle de carte graphique ; sans valeur, celui de libvirt, suffisant pour une console texte |
| `cards` | Cartes réseau : réseau, adresse MAC, puis adresse fixe, DHCP ou rien |
| `vlans` | Interfaces VLAN, pour FW01 seulement (vide par défaut) |
| `pool`, `base_image` | Pool libvirt des disques, chemin de l'image de base sur l'hôte |
| `admin_user`, `ssh_keys` | Compte d'administration et clés SSH autorisées |

Il renvoie `uuid`, l'identifiant de la VM dans libvirt.

Ce module n'a pas d'Ansible : chaque étape configure sa VM avec ses propres rôles.
