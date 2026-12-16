# vinoveritas

TP **« Sécurisation d'une infrastructure Windows »** (IRIS) : le rapport Typst et le labo OpenTofu / Ansible sur Google Cloud (KVM/libvirt par virtualisation imbriquée) dans un seul dépôt.

Les machines Windows et pfSense du sujet sont remplacées, par choix de l'auteur, par Debian 13 (pare-feu nftables FW01, Samba AD sur DC01, Samba sur FS01) et Ubuntu Desktop (CLIENT01) ; l'écart est expliqué dans le rapport.

- **[Documentation complète en ligne (MkDocs Material)](https://dvxam.github.io/vinoveritas/)**
- **[Rapport complet en ligne](https://dvxam.github.io/vinoveritas/rapport/)** · **[Télécharger le PDF](https://dvxam.github.io/vinoveritas/rapport.pdf)**

## Structure du dépôt

```text
report/          Rapport du TP en Typst (sections, données YAML, captures et preuves)
infra/
  1-host/        Étape 1 : VM hôte KVM/libvirt sur GCP (OpenTofu + Ansible)
  2-network/     Étape 2 : réseaux libvirt isolés et VM Open vSwitch
  3-firewall/    Étape 3 : FW01, pare-feu Debian (nftables, DHCP Kea, DNS Unbound)
  4-admin/       Étape 4 : ADMIN01, poste d'administration
  5-dc/          Étape 5 : DC01, Samba AD DC
  6-files/       Étape 6 : FS01, serveur de fichiers Samba
  7-client/      Étape 7 : CLIENT01, Ubuntu Desktop joint au domaine
  ansible/       Inventaire, variables (adressage, comptes, partages) et rôles partagés
  modules/       Modules OpenTofu communs (debian_vm)
  bin/lab-ssh    Accès SSH par IAP basé sur mise.toml
docs/            Sources Markdown de la documentation (MkDocs Material)
mise.toml        Versions des outils et tâches de chaque étape
```

## Démarrage rapide

Prérequis sur Mac : [mise](https://mise.jdx.dev), le [SDK gcloud](https://cloud.google.com/sdk/docs/install) authentifié sur le projet `vinoveritas-1312` et une clé SSH `~/.ssh/id_ed25519.pub`.

```bash
mise install          # Installe opentofu, uv, ansible-core, typst et pandoc
mise run lab:up       # Déploie les étapes 1 à 7 dans l'ordre et génère les preuves
mise run lab:down     # Détruit toutes les VM et les secrets du domaine, après confirmation
mise run report:pdf   # Compile report/build/rapport.pdf
mise run docs:serve   # Prévisualise la documentation en local
```

## Documentation détaillée

| Page | Contenu |
|---|---|
| [Accueil](docs/index.md) | Contexte Vino Veritas, objectifs et accès au rapport |
| [Architecture](docs/architecture.md) | Schémas GCP / KVM / OVS / FW01, plan d'adressage `10.50.0.0/16` et accès IAP |
| [Étape 1 — Hôte GCP](docs/labo/etape-1-host.md) | Prérequis, premier lancement, bucket GCS, Cockpit, contrôles et coûts |
| [Étape 2 — Réseaux et OVS](docs/labo/etape-2-network.md) | Réseau `nat`, segments isolés, pont Open vSwitch et ports VLAN |
| [Étape 3 — Pare-feu FW01](docs/labo/etape-3-firewall.md) | Réseau par cloud-init, nftables, Kea, Unbound, règles temporaires F21/F22 (`firewall:*`) |
| [Étape 4 — ADMIN01](docs/labo/etape-4-admin.md) | Poste d'administration Debian, APT en HTTPS, SSH durci (`admin:*`) |
| [Étape 5 — DC01](docs/labo/etape-5-dc.md) | Samba AD DC, DNS, NTP, OU, comptes et groupes, secrets (`dc:*`) |
| [Étape 6 — FS01](docs/labo/etape-6-files.md) | Samba membre du domaine, partages, ACL, SMB 3 chiffré, audit (`files:*`) |
| [Étape 7 — CLIENT01](docs/labo/etape-7-client.md) | Ubuntu Desktop, realmd/SSSD, administrateurs locaux, F21 (`client:*`) |
| [Plan de migration](docs/plan-migration-linux.md) | Remplacement de pfSense et de Windows : décisions, état et points ouverts |
| [Commandes](docs/commandes.md) | Référence complète des tâches `mise` |
| [Rapport & CI](docs/rapport-et-ci.md) | Typst, traçabilité YAML, preuves, Conventional Commits et GitHub Actions |
