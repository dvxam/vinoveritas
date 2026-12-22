# Étape 1 — La VM hôte

Cette étape loue une grosse machine chez Google Cloud et la prépare à héberger toutes les autres VM du labo.

Détails, prérequis et premier lancement : [docs/labo/etape-1-host.md](../../docs/labo/etape-1-host.md).

## Ce que fait OpenTofu (`tofu/`)

Il crée la VM `lab-vm-host` et le réseau qui l'entoure. La VM n'a pas d'adresse publique : on y entre par IAP, elle sort par Cloud NAT.

```mermaid
flowchart LR
    mac["Mac"]
    iap["IAP<br/>vérifie le compte Google"]
    net["Internet"]

    subgraph gcp["Google Cloud, réseau lab"]
        fw["Pare-feu<br/>SSH depuis IAP seulement"]
        subgraph sub["Sous-réseau host, 10.10.0.0/24"]
            vm["lab-vm-host<br/>Debian 13, 8 vCPU, 64 Gio<br/>virtualisation imbriquée"]
        end
        nat["Cloud NAT"]
    end

    mac --> iap --> fw -- "22/tcp" --> vm
    vm -- "sortie" --> nat --> net
```

| Fichier | Rôle |
|---|---|
| `apis.tf` | Active les API Compute et IAP du projet |
| `network.tf` | Réseau, sous-réseau, Cloud NAT et règle SSH depuis IAP |
| `host.tf` | La VM et son compte de service (journaux et métriques) |

## Ce que fait Ansible (`ansible/`)

Il transforme cette Debian vide en hyperviseur. Les rôles passent dans l'ordre (`cockpit` est [partagé](../ansible/README.md) avec FS01) :

```mermaid
flowchart LR
    libvirt["1. libvirt<br/>installe KVM, QEMU et libvirt"]
    images["2. images<br/>télécharge Debian 13 et Ubuntu 26.04"]
    cockpit["3. cockpit<br/>interface web, sur 127.0.0.1:9090"]
    verify["4. contrôles<br/>lecture seule"]

    libvirt --> images --> cockpit --> verify
```

Les images ne sont téléchargées qu'une fois : les disques de toutes les VM s'appuient dessus.

## Lancer

```bash
mise run host:up       # OpenTofu, Ansible, puis contrôles et preuve
mise run host:verify   # Contrôles seuls
```
