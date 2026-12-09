# vinoveritas

TP **« Sécurisation d'une infrastructure Windows »** (IRIS) : le rapport Typst et le labo OpenTofu / Ansible sur Google Cloud (KVM/libvirt par virtualisation imbriquée) dans un seul dépôt.

- **[Documentation complète en ligne (MkDocs Material)](https://dvxam.github.io/vinoveritas/)**
- **[Rapport complet au format PDF](https://dvxam.github.io/vinoveritas/rapport.pdf)** · **[Version HTML](https://dvxam.github.io/vinoveritas/rapport.html)**

## Structure du dépôt

```text
report/          Rapport du TP en Typst (sections, données YAML, captures et preuves)
infra/
  1-host/        Étape 1 : VM hôte KVM/libvirt sur GCP (OpenTofu + Ansible)
  2-network/     Étape 2 : réseaux libvirt isolés et VM Open vSwitch
  3-pfsense/     Étape 3 : VM pfSense CE 2.7.2, ISO d'amorçage et règles de filtrage
  modules/       Modules OpenTofu communs (debian_vm)
  bin/lab-ssh    Accès SSH par IAP basé sur mise.toml
docs/            Sources Markdown de la documentation (MkDocs Material)
mise.toml        Versions des outils et tâches de chaque étape
```

## Démarrage rapide

Prérequis sur Mac : [mise](https://mise.jdx.dev), le [SDK gcloud](https://cloud.google.com/sdk/docs/install) authentifié sur le projet `vinoveritas-1312` et une clé SSH `~/.ssh/id_ed25519.pub`.

```bash
mise install          # Installe opentofu, uv, ansible-core, typst et pandoc
mise run lab:up       # Déploie les étapes 1 à 3 dans l'ordre et génère les preuves
mise run report:pdf   # Compile report/build/rapport.pdf
mise run docs:serve   # Prévisualise la documentation en local
```

## Documentation détaillée

| Page | Contenu |
|---|---|
| [Accueil](docs/index.md) | Contexte Vino Veritas, objectifs et accès au rapport |
| [Architecture](docs/architecture.md) | Schémas GCP / KVM / OVS / pfSense, plan d'adressage `10.50.0.0/16` et accès IAP |
| [Étape 1 — Hôte GCP](docs/labo/etape-1-host.md) | Prérequis, premier lancement, bucket GCS, Cockpit, contrôles et coûts |
| [Étape 2 — Réseaux et OVS](docs/labo/etape-2-network.md) | Réseau `nat`, segments isolés, pont Open vSwitch et ports VLAN |
| [Étape 3 — pfSense](docs/labo/etape-3-pfsense.md) | ISO `BOOTSTRAP`, installation console, `pfsensible.core`, règles et secrets |
| [Commandes](docs/commandes.md) | Référence complète des tâches `mise` |
| [Rapport & CI](docs/rapport-et-ci.md) | Typst, traçabilité YAML, preuves, Conventional Commits et GitHub Actions |
