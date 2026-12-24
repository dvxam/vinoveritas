# Étape 3 — Le pare-feu (FW01)

**FW01** est le point de passage obligé de tout le réseau de Vino Veritas : il sépare les quatre zones de l'entreprise (administration, serveurs, postes, sauvegardes) et contrôle tous les accès vers Internet.

Son principe est simple : **tout ce qui n'est pas explicitement autorisé est bloqué et enregistré**. Si un poste collaborateur est infecté, il ne peut donc pas atteindre librement le serveur d'administration ni les sauvegardes.

!!! abstract "En bref"
    - **Rôle** : pare-feu, routeur entre les 4 zones, distribution d'adresses aux postes (DHCP), résolveur DNS interne, horloge réseau et transfert des journaux.
    - **Emplacement** : passerelle `.1` de chaque zone (`10.50.10.1` à `10.50.40.1`).
    - **Risques traités** : propagation d'une attaque entre zones, accès non autorisés depuis l'extérieur ([Mission 2 — Flux](../rapport/mission-2.md#m2-flux), [Mission 3 — Pare-feu](../rapport/mission-3.md#m3)).
    - **Déployer** : `mise run up firewall` · **Vérifier** : `mise run verify firewall`

## Comment il fonctionne

Chaque connexion qui traverse FW01 est comparée à la liste fermée des flux autorisés. Si elle correspond, elle passe ; sinon, elle est bloquée et une trace est envoyée vers le serveur de journaux (`SIEM01`).

```mermaid
flowchart LR
    paquet["Connexion venant<br/>d'une zone"]
    regle{"Autorisée par<br/>la matrice de flux ?"}
    ok["Transmise"]
    ko["Bloquée et<br/>enregistrée"]
    siem["SIEM01<br/>(journaux)"]

    paquet --> regle
    regle -- "oui" --> ok
    regle -- "non" --> ko
    ko --> siem
```

Une fois FW01 déployé, toutes les machines des étapes suivantes sortent par lui dès leur démarrage (dans la limite des règles), sans aucune carte temporaire sur le réseau `nat`.

## Déployer et utiliser

**Prérequis** : l'hôte cloud doit être démarré (`mise run start`) et l'étape 2 (réseaux et commutateur OVS) en place.

```bash
mise run up firewall     # Crée FW01, applique les règles et enregistre la preuve
mise run ssh fw01        # Ouvre une session SSH sur FW01 (équivalent : mise run ssh firewall)
```

Pour lancer OpenTofu ou Ansible séparément, ou oublier la clé SSH après recréation :

```bash
mise run apply firewall
mise run ansible firewall
mise run forget-key fw01
```

*(Committer le fichier `.terraform.lock.hcl` de `infra/3-firewall/tofu/` s'il a été créé ou mis à jour.)*

### Ouvrir un accès temporaire vers les postes (règle F21)

En temps normal, même la zone d'administration ne peut pas ouvrir de session SSH sur les postes collaborateurs. Pour installer ou mettre à jour `CLIENT01`, on active temporairement la règle **F21** (SSH d'`ADMIN` vers `POSTES`) le temps de l'intervention, puis on la referme aussitôt :

```bash
mise run firewall:open-f21   # Autorise temporairement l'administration des postes
mise run firewall:close      # Retire toutes les règles temporaires (F21, F22)
```

*(Les tâches `mise run up client` et `mise run supervision:client` ouvrent puis referment automatiquement F21, même en cas d'échec.)*

### Ce qui est vérifié automatiquement

`mise run verify firewall` (et `mise run proof firewall`, enregistrée en [Annexe B](../rapport/annexe-b.md)) contrôle en lecture seule :

- l'adresse de sortie WAN et la présence des 4 passerelles VLAN avec routage activé ;
- le chargement de toutes les règles permanentes et **l'absence des règles temporaires** ;
- le NAT sortant et le bon fonctionnement des services (pare-feu, DHCP, DNS, horloge, transfert de journaux) ;
- l'accès d'administration limité par clé SSH depuis la zone `ADMIN` uniquement (fermé côté WAN).

---

## Sous le capot (détails techniques)

??? info "Machine virtuelle et interfaces VLAN — OpenTofu (`infra/3-firewall/tofu/`)"
    ```mermaid
    flowchart LR
        nat["Réseau nat<br/>vers Internet"]
        ovs["VM ovs"]

        subgraph fw["VM fw01 (Debian 13)"]
            wan["Carte wan<br/>DHCP"]
            trunk["Carte trunk<br/>sans adresse"]
            a["admin · VLAN 10 · 10.50.10.1"]
            s["serveurs · VLAN 20 · 10.50.20.1"]
            p["postes · VLAN 30 · 10.50.30.1"]
            b["sauvegarde · VLAN 40 · 10.50.40.1"]
        end

        nat --- wan
        trunk --- a & s & p & b
        ovs == "seg-trunk 802.1Q" === trunk
    ```

    - **VM `fw01`** (`fw01.tf`, module `infra/modules/debian_vm`) : Debian 13, 2 vCPU, 1 Gio de RAM, disque 8 Gio. FW01 remplace le pfSense du sujet : tout est déclaré en code, sans installation manuelle à la console ([Contexte — Écart au sujet](../rapport/contexte.md#ctx-ecart)).
    - **Cartes nommées par `cloud-init`** (`set-name` sur adresse MAC) :
      - `wan` sur `nat` (`02:50:00:00:00:00`), en DHCP (simule le réseau de l'école) ;
      - `trunk` sur `seg-trunk` (`02:50:00:00:00:01`), trunk 802.1Q sans adresse IP.
    - **Interfaces VLAN** portées par `trunk` (reprises dans `infra/ansible/group_vars/all.yml`) :

    | Interface | VLAN | Passerelle |
    |---|---:|---|
    | `admin` | 10 | `10.50.10.1/24` |
    | `serveurs` | 20 | `10.50.20.1/24` |
    | `postes` | 30 | `10.50.30.1/24` |
    | `sauvegarde` | 40 | `10.50.40.1/24` |

??? info "Services et règles de filtrage — Ansible (`infra/3-firewall/ansible/`)"
    - **Chemin d'accès** : rebond `Mac → IAP → lab-vm-host → ovs → 10.50.10.1` (`debian`, défini dans `infra/ssh_config`, flux **F13**). SSH est ouvert uniquement sur `admin`, jamais sur `wan` (flux refusé **X2**).
    - **nftables** : routage IPv4 activé, NAT sortant (`masquerade`) sur `wan`, politique par défaut `drop` journalisée en entrée et en transit, une règle commentée par flux autorisé de la mission 2 (`F1`, `F7`, …), ensembles nommés (`PRIVATE_NETS`, ports AD, ports Zabbix/Wazuh…). Les règles sont déclarées dans `infra/3-firewall/ansible/host_vars/fw01.yml`.
    - **Sortie filtrée d'ADMIN (`SORTIE_ADMIN`, flux F18)** : nftables ne résout pas les noms de domaine ; un minuteur résout chaque minute les domaines autorisés auprès d'Unbound et conserve chaque adresse IP 24 heures (les miroirs derrière CDN tournent régulièrement).
    - **Kea (DHCP)** : actif uniquement sur `postes` (`10.50.30.100` à `.199`, DNS = `DC01`, domaine `vinoveritas.local`), avec deux réservations : `10.50.30.100` pour `CLIENT01`, afin qu'Ansible puisse le joindre avant son inscription DNS, et `10.50.30.110` pour `WIN01` ; les règles de filtrage visent toujours toute la zone `POSTES`.
    - **Unbound (DNS)** : réservé à `DC01` (F9), `OVS` et `BACKUP01` (F19), fermé aux postes (X5) et à `ADMIN01`.
    - **chrony (NTP)** : source d'heure de `DC01` (F9).
    - **rsyslog** : envoie les journaux noyau (blocages nftables) et d'authentification à `SIEM01` (`10.50.20.30:514`, F26).
    - **Règles temporaires (`firewall_enable`)** : F21 (SSH d'ADMIN vers POSTES) et F22 (SSH d'ADMIN01 vers BACKUP01) ne sont chargées que lorsqu'elles sont passées explicitement (`mise run firewall:open-f21`, `firewall:open-f22`).

??? note "Code source et correspondance dans le rapport"
    - Dossier IaC : `infra/3-firewall/` (`tofu/fw01.tf`, `ansible/firewall.yml`, rôle `firewall`)
    - Contrôles : `infra/3-firewall/ansible/roles/firewall/tasks/verify.yml`
    - Rapport : [Mission 2 — Matrice des flux](../rapport/mission-2.md#m2-flux) · [Mission 3 — Filtrage](../rapport/mission-3.md#m3-filtrage) · [Annexe A](../rapport/annexe-a.md#annexe-fw01) · [Annexe B](../rapport/annexe-b.md)
