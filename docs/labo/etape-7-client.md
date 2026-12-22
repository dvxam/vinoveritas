# Étape 7 — Le poste collaborateur (CLIENT01)

**CLIENT01** représente le poste de travail quotidien des équipes de Vino Veritas (bureaux et chai). Il tourne sous **Ubuntu Desktop** et est rattaché au domaine `vinoveritas.local`.

Les collaborateurs y ouvrent leur session avec leur compte nominatif et **sans aucun droit d'administration locale**. À l'inverse, les comptes d'administration du domaine (`adm-*` et `Administrator`) sont **refusés** sur ce poste afin d'éviter le vol de privilèges.

!!! abstract "En bref"
    - **Rôle** : poste bureautique joint au domaine, durci (aucun compte utilisateur dans `sudo`, mises à jour automatiques, pare-feu local).
    - **Emplacement** : zone `POSTES` (VLAN 30, adresse distribuée par DHCP : `10.50.30.100`).
    - **Risques traités** : utilisateurs administrateurs de leur poste, vol de session administrateur ([Mission 4 — Jonction](../rapport/mission-4.md#m4-client01), [Mission 6 — Poste client](../rapport/mission-6.md)).
    - **Déployer** : `mise run up client` *(gère automatiquement l'accès temporaire F21)*

## Comment le poste est configuré sans ouvrir la zone POSTES en permanence

En fonctionnement normal, le pare-feu `FW01` interdit les connexions d'administration vers les postes collaborateurs. La commande `mise run up client` ouvre donc la règle temporaire **F21** uniquement pendant le déploiement, puis la referme automatiquement — même si une erreur survient :

```mermaid
flowchart LR
    open["1. Ouvre F21<br/>sur FW01"]
    tofu["2. Crée la VM<br/>client01"]
    role["3. Configure le poste<br/>et rejoint le domaine"]
    proof["4. Vérifie et<br/>enregistre la preuve"]
    close["5. Referme F21<br/>automatiquement"]

    open --> tofu --> role --> proof --> close
```

## Déployer et utiliser

**Prérequis** : `FW01` (étape 3) et `DC01` (étape 5) doivent être en place.

```bash
# Enchaîne ouverture de F21, création, configuration, preuve puis fermeture de F21
mise run up client
```

Pour ouvrir une session SSH ou relancer une étape ponctuelle sur `CLIENT01`, ouvrir puis refermer F21 explicitement :

```bash
mise run firewall:open-f21
mise run ssh client01      # ou : mise run ansible client / mise run verify client
mise run firewall:close
```

En cas de recréation de la VM :

```bash
mise run forget-key client01
```

Pour tester l'ouverture de session graphique d'un collaborateur (par exemple `sophie.morel`), ouvrir la console de `CLIENT01` dans **Cockpit** (`mise run cockpit` → [https://localhost:9090](https://localhost:9090)). Les mots de passe initiaux sont indiqués dans [Mots de passe et accès](mots-de-passe.md).

### Ce qui est vérifié automatiquement

`mise run verify client` (et `mise run proof client`, enregistrée en [Annexe B](../rapport/annexe-b.md), F21 ouverte) contrôle en lecture seule :

- l'adresse IP et le serveur DNS (`DC01`) reçus du serveur DHCP de `FW01` ;
- la jonction effective au domaine `vinoveritas.local` ;
- le refus d'ouverture de session pour les comptes d'administration du domaine ;
- l'absence de tout compte du domaine dans le groupe `sudo` ;
- l'impossibilité pour un collaborateur d'ouvrir le dossier personnel d'un autre utilisateur du poste.

---

## Sous le capot (détails techniques)

??? info "Machine virtuelle et DHCP — OpenTofu (`infra/7-client/tofu/`)"
    - **Image** : image cloud Ubuntu 26.04 LTS (serveur) téléchargée à l'étape 1 ; le bureau graphique est installé ensuite par Ansible.
    - **VM `client01`** (`client.tf`, module `infra/modules/debian_vm`) : 2 vCPU, 4 Gio de RAM, carte graphique `virtio` (résolution adaptée à la console Cockpit).
    - **Réseau** : une seule carte sur `seg-cli` (VLAN 30), MAC `02:50:00:00:30:10`, en **DHCP** (`wait = false`, libvirt ne voyant pas le bail de `FW01`). Kea réserve `10.50.30.100` à cette adresse MAC pour qu'Ansible puisse joindre le poste ; les règles de filtrage de `FW01` visent toujours toute la zone `POSTES`.

??? info "Bureau, jonction au domaine et durcissement — Ansible (`infra/7-client/ansible/`)"
    - **Accès Ansible** : compte `ubuntu`, via `infra/ssh_config`, uniquement lorsque la règle temporaire **F21** (SSH d'`ADMIN` vers `POSTES`) est ouverte sur `FW01`.
    - **Étapes du rôle `client`** :
      1. installe le bureau Ubuntu Desktop et les outils de jonction (`realmd`, `sssd`) puis redémarre pour afficher l'écran de connexion ;
      2. active les mises à jour automatiques de sécurité (`unattended-upgrades`) ;
      3. synchronise l'heure sur `DC01`, puis joint le poste au domaine (`realm join`) dans l'OU `Postes` avec création automatique du répertoire personnel au premier login ;
      4. ferme les dossiers personnels aux autres utilisateurs (`HOME_MODE 0700`, dossiers existants compris) : tous les comptes du domaine ont le même groupe principal, et le mode `0750` d'Ubuntu les laisserait se lire entre eux (mesure 5) ;
      5. autorise les comptes du domaine tout en **refusant les administrateurs du domaine** (mesure 7) ;
      6. retire tout compte du domaine du groupe `sudo` — seul le compte d'administration local `ubuntu` reste dans `sudo` (mesure 1) ;
      7. active le pare-feu local (`ufw`), bloquant tout en entrée sauf SSH depuis la zone `ADMIN`.

??? note "Code source et correspondance dans le rapport"
    - Dossier IaC : `infra/7-client/` (`tofu/client.tf`, `ansible/client.yml`, rôle `client`)
    - Contrôles : `infra/7-client/ansible/roles/client/tasks/verify.yml`
    - Rapport : [Mission 4 — Jonction](../rapport/mission-4.md#m4-client01) · [Mission 6 — Poste client](../rapport/mission-6.md) · [Annexe A](../rapport/annexe-a.md#annexe-ad) · [Annexe B](../rapport/annexe-b.md)
