# Étape 11 — Le poste Windows (WIN01)

**WIN01** est un poste **Windows 11** ajouté au labo pour le projet SIEM. Il est placé dans la zone `POSTES`, à côté de `CLIENT01`.

C'est la seule machine du labo que le code ne configure pas : OpenTofu crée une VM vide avec l'ISO d'installation, puis **Windows s'installe à la main** dans la console Cockpit.

!!! abstract "En bref"
    - **Rôle** : poste Windows 11, hors domaine, pour le projet SIEM.
    - **Emplacement** : zone `POSTES` (VLAN 30, adresse réservée par DHCP : `10.50.30.110`).
    - **Déployer** : copier l'ISO, `mise run ansible firewall`, `mise run apply windows`, puis installer Windows.
    - **Facultatif** : `mise run lab:up` ne lance pas cette étape.

## 1. Copier l'ISO sur l'hôte

**Prérequis** : les étapes 1 à 3 et `DC01` (étape 5, DNS des postes) doivent être en place.

Télécharger **Windows 11 Enterprise, édition d'évaluation, 64 bits** depuis le [Microsoft Evaluation Center](https://www.microsoft.com/evalcenter/evaluate-windows-11-enterprise), et aucune autre source. Le téléchargement passe par le navigateur : il n'est donc pas automatisé avec les autres images de l'étape 1.

Depuis la racine du dépôt, en adaptant le nom du fichier téléchargé :

```bash
iso=~/Downloads/windows-11-eval.iso
base=/var/lib/libvirt/images/base

infra/bin/lab-ssh lab-vm-host df -h /var/lib/libvirt/images   # place libre sur l'hôte
infra/bin/lab-ssh lab-vm-host "sudo tee $base/windows-11-eval.iso.part > /dev/null" < "$iso"

# Les deux empreintes doivent être identiques
shasum -a 256 "$iso"
infra/bin/lab-ssh lab-vm-host sudo sha256sum $base/windows-11-eval.iso.part

# Seulement si elles le sont
infra/bin/lab-ssh lab-vm-host sudo mv $base/windows-11-eval.iso.part $base/windows-11-eval.iso
```

## 2. Créer la VM

```bash
mise run ansible firewall   # Réservation DHCP de WIN01 sur FW01
mise run plan windows       # Ne doit que créer des ressources
mise run apply windows
```

## 3. Installer Windows

1. Lancer `mise run cockpit`, puis ouvrir [https://localhost:9090](https://localhost:9090), *Machines*, `win01`.
2. Ouvrir la console, choisir **Force reset**, cliquer dans la console, puis appuyer sur une touche dès que « Press any key to boot from CD » s'affiche. Le message ne reste que quelques secondes : recommencer s'il est manqué.
3. Installer Windows 11 sur le disque vide. Au redémarrage, **n'appuyer sur aucune touche**.
4. Pour créer un compte local plutôt qu'un compte Microsoft : *Sign-in options*, puis *Domain join instead*.
5. Nommer l'ordinateur `WIN01`, puis vérifier avec `ipconfig` que son adresse est `10.50.30.110`.

!!! warning "Le code ne sait pas reconstruire WIN01"
    Une fois Windows installé, son disque est protégé (`prevent_destroy`) : OpenTofu refuse tout plan qui le détruirait. Aucune sauvegarde du labo ne couvre cette machine.

---

## Sous le capot (détails techniques)

??? info "Machine virtuelle — OpenTofu (`infra/11-windows/tofu/`)"
    - **VM `win01`** (`windows.tf`, module `infra/modules/windows_vm`) : 2 vCPU, 8 Gio de RAM, disque de 80 Gio.
    - **Exigences de Windows 11** : UEFI avec Secure Boot (clés Microsoft enregistrées dans le micrologiciel) et TPM 2.0 virtuel à état persistant (`swtpm`).
    - **Pilotes** : disque SATA et carte réseau `e1000e`, car Windows ne fournit pas de pilotes VirtIO.
    - **Démarrage** : le disque, puis l'ISO. Un disque vide laisse la main à l'ISO ; ensuite, Windows démarre depuis le disque.
    - **Horloge** : à l'heure de Paris, car Windows lit l'horloge matérielle en heure locale.
    - **Console** : VNC sur `127.0.0.1`, relayé par Cockpit, avec une tablette USB qui garde le pointeur aligné.

??? info "Réseau et pare-feu"
    - Une seule carte sur `seg-cli`, le segment de `CLIENT01`, MAC `02:50:00:00:30:11`. Kea réserve `10.50.30.110` à cette adresse.
    - Aucune règle propre à `WIN01` : les flux de la zone `POSTES` s'appliquent (web F8, services de `DC01` F1 à F6, agent Wazuh F23).

??? note "Code source"
    - Dossier IaC : `infra/11-windows/tofu/`
    - Module : `infra/modules/windows_vm/`
    - Réservation DHCP : `infra/3-firewall/ansible/host_vars/fw01.yml`
