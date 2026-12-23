# Guide du labo — Vue d'ensemble et démarrage

Ce guide explique comment déployer, piloter et vérifier pas à pas la maquette complète de **Vino Veritas** sur Google Cloud.

Chaque page d'étape suit la même progression en trois niveaux :

1. **En clair** : à quoi sert la machine et comment elle fonctionne (schéma simple).
2. **Déployer et vérifier** : les commandes `mise` et les contrôles automatiques.
3. **Sous le capot** : les détails techniques OpenTofu et Ansible rangés dans des blocs dépliables.

---

## Prérequis (poste Mac)

- **[mise](https://mise.jdx.dev)** (`brew install mise`, puis [activation dans le shell](https://mise.jdx.dev/getting-started.html)). Depuis la racine du dépôt, `mise install` installe automatiquement les versions exactes d'OpenTofu, `uv`, Ansible, Typst et Pandoc (sans installer de Python supplémentaire).
- **[SDK gcloud](https://cloud.google.com/sdk/docs/install)** authentifié sur le projet Google Cloud `vinoveritas-1312` (droits Compute, IAM, Service Usage et tunnel IAP).
- Une **clé SSH** `~/.ssh/id_ed25519.pub`.

*Pour le premier paramétrage du projet GCP et du bucket d'état OpenTofu, suivre [Étape 1 — Hôte cloud (GCP)](etape-1-host.md#premier-lancement).*

---

## Ordre des 12 étapes

Les étapes s'enchaînent dans l'ordre numérique : chaque brique s'appuie sur la précédente.

```mermaid
flowchart LR
    e1["1. Hôte GCP"] --> e2["2. Réseaux & OVS"] --> e3["3. Pare-feu FW01"]
    e3 --> e4["4. ADMIN01"]
    e3 --> e5["5. Annuaire DC01"]
    e5 --> e6["6. Fichiers FS01"]
    e5 --> e7["7. Poste CLIENT01"]
    e6 & e7 --> e8["8. Supervision Zabbix"] --> e9["9. Détection Wazuh"]
    e6 --> e10["10. Sauvegardes BACKUP01"]
    e6 --> e11["11. Accès externe Nextcloud"]
    e6 --> e12["12. Assistant IA01"]
```

| Étape | Page | Ce qu'elle met en place | Commande unique |
|---:|---|---|---|
| 1 | [Hôte cloud (GCP)](etape-1-host.md) | VM hôte KVM/libvirt, images Debian/Ubuntu, Cockpit | `mise run up host` |
| 2 | [Réseau et commutateur (OVS)](etape-2-network.md) | Réseau `nat`, 11 segments isolés, pont Open vSwitch et VLAN | `mise run up network` |
| 3 | [Pare-feu (FW01)](etape-3-firewall.md) | Routage, filtrage nftables, DHCP, DNS, horloge et journaux | `mise run up firewall` |
| 4 | [Poste d'administration (ADMIN01)](etape-4-admin.md) | Poste d'administration dédié hors domaine et ses outils | `mise run up admin` |
| 5 | [Annuaire et comptes (DC01)](etape-5-dc.md) | Domaine Active Directory (Samba AD), OU, comptes et groupes | `mise run up dc` |
| 6 | [Serveur de fichiers (FS01)](etape-6-files.md) | Partages par service, droits, chiffrement SMB 3, audit, Cockpit | `mise run up files` |
| 7 | [Poste collaborateur (CLIENT01)](etape-7-client.md) | Poste Ubuntu Desktop joint au domaine, sans droits admin | `mise run up client` |
| 8 | [Supervision (SUPERVISION01)](etape-8-supervision.md) | Serveur Zabbix 7.0 LTS et agents actifs chiffrés | `mise run up supervision` + `supervision:client` |
| 9 | [Détection SIEM (SIEM01)](etape-9-siem.md) | Serveur Wazuh 4.14, agents et règles de détection | `mise run up siem` + `siem:client` |
| 10 | [Sauvegardes (BACKUP01)](etape-10-backup.md) | Dépôt restic chiffré, sauvegarde de FS01 et de l'annuaire, restauration | `mise run up backup` |
| 11 | [Accès externe (Nextcloud)](etape-11-nextcloud.md) | DMZ, portail HTTPS et Nextcloud pour les commerciaux itinérants | `mise run up nextcloud` + `nextcloud:agents` |
| 12 | [Assistant local (IA01)](etape-12-ia.md) | Petit modèle de langue qui répond à partir des documents que chacun a le droit de lire | `mise run up ia` + `ia:agents` |

---

## Piloter tout le labo au quotidien

```bash
# Déployer les 12 étapes dans l'ordre (s'arrête à la première erreur)
mise run lab:up

# Régénérer les preuves de contrôle (étapes 1 à 6, 8, 9, 11 et 12 ; CLIENT01 et BACKUP01 passent par up)
mise run lab:proof

# Tester le labo entre machines (flux, annuaire, partages)
mise run lab:test

# Ouvrir les interfaces web (Ctrl-C pour fermer le tunnel)
mise run cockpit           # Consoles des VM sur l'hôte : https://localhost:9090
mise run files:web         # Fichiers et droits sur FS01 : https://localhost:9092
mise run supervision:web   # Console Zabbix : https://localhost:8443
mise run siem:web          # Console Wazuh : https://localhost:8444
mise run backup:web        # Console Backrest : http://localhost:9898
mise run nextcloud:web     # Nextcloud, vu de l'extérieur : https://localhost:8445
mise run ia:web            # Assistant : https://localhost:8446

# Afficher tous les comptes et mots de passe (en local, sans connexion)
mise run passwords
```

### Maîtriser les coûts Google Cloud

La VM hôte est facturée tant qu'elle reste allumée (le disque reste facturé en permanence, et Cloud NAT au volume sortant). Penser à l'arrêter en fin de session :

```bash
mise run stop    # Arrête lab-vm-host en fin de séance
mise run start   # La redémarre avant de reprendre
```

---

## Sous le capot — Briques partagées

??? info "Comment fonctionnent OpenTofu, Ansible et le module `debian_vm`"
    - **Séparation claire** : chaque dossier `infra/<étape>/` contient `tofu/` (création de la VM et de ses cartes réseau dans libvirt ou GCP) et `ansible/` (configuration système + contrôles en lecture seule `verify.yml`).
    - **Module partagé `infra/modules/debian_vm/`** : utilisé par toutes les VM des étapes 2 à 11 (Debian 13 comme Ubuntu 26.04). Il crée un disque léger appuyé sur l'image de base de l'étape 1, génère l'ISO `cloud-init` (nom, compte, clé SSH, réseau, VLAN) et démarre la VM.
    - **Ansible partagé `infra/ansible/`** : centralise l'inventaire (`inventory.yml`), toutes les données communes (`group_vars/all.yml` : adressage, utilisateurs `ad_users`, matrice `shares`, chemins de secrets), les rôles réutilisables (`debian_base`, `samba_dc`, `ad_directory`, `ad_passwords`, `file_server`, `cockpit`) et le plugin `callback_plugins/proof.py` qui enregistre les preuves dans `report/preuves/`.
    - **Accès SSH centralisé** : tout passe par `infra/ssh_config` et `infra/bin/lab-ssh` (voir [Architecture — Chaîne SSH](../architecture.md)).
    - **Secrets hors Git** : les mots de passe aléatoires (`Administrator`, Zabbix, Wazuh, sauvegardes) sont créés au premier lancement dans `infra/ansible/secrets/` (ignoré par Git). Détails dans [Mots de passe et accès](mots-de-passe.md).
