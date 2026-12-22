# Étape 2 — Le réseau et le commutateur (OVS)

Cette étape pose le **câblage virtuel** du labo : des câbles isolés pour chaque machine et un commutateur réseau (**Open vSwitch**, `OVS`) qui sépare l'entreprise en cinq quartiers étanches (VLAN 10 à 40).

Une fois ce commutateur en place, deux machines qui ne sont pas dans la même zone ne peuvent plus se parler directement : elles sont obligées de passer par le pare-feu (`FW01`, étape 3).

!!! abstract "En bref"
    - **Rôle** : commutation réseau et isolement des 4 VLAN (`ADMIN`, `SERVEURS`, `POSTES`, `SAUVEGARDE`).
    - **Emplacement** : zone `ADMIN` (`10.50.10.2`), plus une interface temporaire d'accès au labo (`192.168.206.2`).
    - **Équivalence sujet** : remplace les *LAN Segments* VMware et joue le rôle d'un commutateur administrable ([Mission 2 — Câblage](../rapport/mission-2.md#m2-cablage)).
    - **Déployer** : `mise run up network` · **Vérifier** : `mise run verify network`

## Comment le commutateur sépare les zones

```mermaid
flowchart LR
    fw["seg-trunk<br/>vers FW01"]
    br0["Pont OVS br0"]
    v10["VLAN 10 · ADMIN<br/>ADMIN01 et mgmt (10.50.10.2)"]
    v20["VLAN 20 · SERVEURS<br/>DC01, FS01, SIEM01, SUPERVISION01"]
    v30["VLAN 30 · POSTES<br/>CLIENT01"]
    v40["VLAN 40 · SAUVEGARDE<br/>BACKUP01"]

    fw == "trunk 802.1Q (tous les VLAN)" === br0
    br0 --- v10
    br0 --- v20
    br0 --- v30
    br0 --- v40
```

## Déployer et utiliser

**Prérequis** : l'hôte cloud doit être démarré (`mise run start`) et l'étape 1 terminée.

```bash
mise run up network     # Crée les réseaux, le pool de disques, la VM OVS et la preuve
mise run ssh ovs        # Ouvre une session SSH sur OVS (équivalent : mise run ssh network)
```

Pour lancer OpenTofu ou Ansible séparément (la VM redémarre une fois lors d'Ansible pour renommer ses cartes réseau), ou oublier la clé SSH après recréation :

```bash
mise run apply network
mise run ansible network
mise run forget-key ovs
```

*(Committer le fichier `.terraform.lock.hcl` de `infra/2-network/tofu/` s'il a été créé ou mis à jour.)*

### Ce qui est vérifié automatiquement

`mise run verify network` (et `mise run proof network`, enregistrée en [Annexe B](../rapport/annexe-b.md)) contrôle en lecture seule :

- **sur l'hôte** : chaque réseau virtuel est actif au démarrage, le réseau `nat` assure la sortie Internet et l'hôte ne porte aucune adresse IP sur les segments isolés ;
- **dans OVS** : chaque port est raccordé au pont `br0` dans son VLAN exact (le trunk sans étiquette d'accès), les cartes sont actives et le port d'administration `mgmt` porte `10.50.10.2/24`.

---

## Sous le capot (détails techniques)

??? info "Réseaux libvirt, pool de disques et VM — OpenTofu (`infra/2-network/tofu/`)"
    ```mermaid
    flowchart LR
        net["Internet"]

        subgraph host["lab-vm-host · libvirt"]
            nat["Réseau nat<br/>192.168.206.0/24"]
            ovs["VM ovs<br/>1 vCPU, 1 Gio"]
            trunk["seg-trunk"]
            segs["seg-admin · seg-dc · seg-fs<br/>seg-siem · seg-supervision<br/>seg-cli · seg-backup"]
            pool[("Pool lab<br/>disques des VM")]
        end

        net --- nat
        nat -- "192.168.206.2<br/>carte temporaire" --- ovs
        ovs --- trunk
        ovs --- segs
        pool -. "disque" .- ovs
    ```

    - **Réseau `nat`** (`192.168.206.0/24`, hôte en `.1`, DHCP `.100`–`.199`, MTU `1460` alignée sur GCP) : simule le réseau de l'école ; libvirt effectue le NAT via `nftables`, puis l'hôte sort par Cloud NAT.
    - **10 segments isolés** (`seg-trunk`, `seg-admin`, `seg-dc`, `seg-fs`, `seg-siem`, `seg-supervision`, `seg-cli`, `seg-backup`, `seg-portail`, `seg-nextcloud`) : ponts sans adresse sur l'hôte, sans DHCP ni routage. Le pont hôte ne filtre pas les étiquettes 802.1Q, laissant `seg-trunk` acheminer tous les VLAN vers `FW01`.
    - **Pool `lab`** (`/var/lib/libvirt/images/lab`) : stocke les disques des VM du labo.
    - **VM `ovs`** (module `infra/modules/debian_vm`, 1 vCPU, 1 Gio de RAM, disque 8 Gio) : compte `debian`, une carte à MAC fixe par segment, plus une carte temporaire sur `nat` (`192.168.206.2`) utilisée comme rebond d'administration depuis le Mac (`infra/ssh_config`).
    - **Fichiers** : `network.tf` (réseau `nat` et les 10 segments), `pool.tf` (pool `lab`), `ovs.tf` (VM `ovs`).
    - **Pilotage libvirt** : OpenTofu se connecte à `qemu+sshcmd://lab-vm-host/system` en invoquant `infra/bin/lab-ssh`.

??? info "Affectation des ports et configuration Open vSwitch — Ansible (`infra/2-network/ansible/`)"
    | Interface (`.link`) | Adresse MAC | Mode / VLAN | Destination |
    |---|---|---|---|
    | `seg-trunk` | `02:50:00:00:01:01` | Trunk 802.1Q | `FW01` (carte `trunk`) |
    | `seg-admin` | `02:50:00:00:01:10` | Accès — VLAN 10 | `ADMIN01` |
    | `seg-dc` | `02:50:00:00:01:20` | Accès — VLAN 20 | `DC01` |
    | `seg-fs` | `02:50:00:00:01:21` | Accès — VLAN 20 | `FS01` |
    | `seg-siem` | `02:50:00:00:01:22` | Accès — VLAN 20 | `SIEM01` |
    | `seg-supervision` | `02:50:00:00:01:23` | Accès — VLAN 20 | `SUPERVISION01` |
    | `seg-cli` | `02:50:00:00:01:30` | Accès — VLAN 30 | `CLIENT01` |
    | `seg-backup` | `02:50:00:00:01:40` | Accès — VLAN 40 | `BACKUP01` |
    | `mgmt` (port interne `br0`) | — | Accès — VLAN 10 | Administration OVS (`10.50.10.2/24`, passerelle `10.50.10.1`, flux F14) |

    Le rôle `ovs` installe Open vSwitch, renomme chaque carte d'après son segment via des fichiers systemd `.link` basés sur l'adresse MAC (avec redémarrage automatique), crée le pont `br0` et ses ports directement par `ovs-vsctl` (la collection `openvswitch.openvswitch` n'étant plus maintenue), puis configure le port interne `mgmt` en VLAN 10 avec une route vers `10.50.0.0/16` via `10.50.10.1`. Le rôle `networks` contrôle les réseaux libvirt depuis l'hôte.

    !!! warning "Double définition à maintenir synchronisée"
        Les segments et adresses MAC de la VM OVS sont déclarés à deux endroits : `infra/2-network/tofu/network.tf` (réseaux et cartes) et `infra/2-network/ansible/host_vars/ovs.yml` (ports et VLAN). Toute modification doit être reportée dans les deux fichiers.

??? note "Code source et correspondance dans le rapport"
    - Dossier IaC : `infra/2-network/` (`tofu/`, `ansible/network.yml`, rôles `networks` et `ovs`)
    - Rapport : [Mission 2 — Câblage](../rapport/mission-2.md#m2-cablage) · [Mission 3 — Réseaux virtuels](../rapport/mission-3.md#m3-reseaux) · [Annexe A](../rapport/annexe-a.md#annexe-reseau) · [Annexe B](../rapport/annexe-b.md)
