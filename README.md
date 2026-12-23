# vinoveritas

Sécurisation de l'infrastructure informatique de **Vino Veritas** (négociant en vins à Bordeaux, 30 collaborateurs) : le rapport complet en Typst (`report/`) et la maquette OpenTofu / Ansible sur Google Cloud (`infra/`) dans un seul dépôt.

- **[Documentation complète en ligne (MkDocs Material)](https://dvxam.github.io/vinoveritas/)** — présentation accessible, guide du labo et rapport intégré
- **[Lire le rapport en ligne](https://dvxam.github.io/vinoveritas/rapport/)** · **[Télécharger le PDF](https://dvxam.github.io/vinoveritas/rapport.pdf)**

*Cadre pédagogique : TP « Sécurisation d'une infrastructure Windows » (IRIS). Les machines Windows et pfSense du sujet sont remplacées, par choix de l'auteur, par Debian 13 (`FW01` nftables, `DC01` Samba AD, `FS01` Samba) et Ubuntu Desktop (`CLIENT01`), tout en conservant le domaine Active Directory `vinoveritas.local`.*

## Démarrage rapide

Prérequis sur Mac : [mise](https://mise.jdx.dev), le [SDK gcloud](https://cloud.google.com/sdk/docs/install) authentifié sur le projet `vinoveritas-1312` et une clé SSH `~/.ssh/id_ed25519.pub`.

```bash
mise install          # Installe opentofu, uv, ansible-core, typst et pandoc
mise run lab:up       # Déploie les étapes 1 à 11 dans l'ordre et génère les preuves
mise run up firewall  # Déploie une seule étape (host, network, firewall, admin, dc, files, client, supervision, siem, backup, nextcloud)
mise run ssh dc01     # Ouvre une session SSH vers une machine via infra/ssh_config
mise run lab:test     # Exécute la recette transverse (flux, AD, partages SMB 3)
mise run report:pdf   # Compile report/build/rapport.pdf
mise run docs:serve   # Prévisualise la documentation en local
```

## Structure du dépôt

```text
report/              Rapport du TP en Typst (sections, données YAML, captures et preuves)
docs/                Sources Markdown du site de documentation (MkDocs Material)
infra/
  ssh_config         Chaîne SSH unique (IAP → hôte → OVS → VM du labo)
  bin/lab            Dispatcher des étapes (plan, apply, ansible, verify, proof, up, ssh)
  bin/lab-ssh        Client SSH basé sur infra/ssh_config
  bin/lab-passwords  Liste des comptes et mots de passe (mise run passwords)
  ansible/           Inventaire, variables partagées (adressage, comptes, partages) et rôles communs
  modules/debian_vm/ Module OpenTofu partagé (VM cloud-init Debian/Ubuntu)
  1-host/            Étape 1 : VM hôte KVM/libvirt sur Google Cloud
  2-network/         Étape 2 : réseaux libvirt isolés et commutateur Open vSwitch
  3-firewall/        Étape 3 : FW01, pare-feu et routeur (nftables, Kea, Unbound)
  4-admin/           Étape 4 : ADMIN01, poste d'administration dédié
  5-dc/              Étape 5 : DC01, contrôleur de domaine Samba AD
  6-files/           Étape 6 : FS01, serveur de fichiers Samba, volume chiffré LUKS2
  7-client/          Étape 7 : CLIENT01, poste collaborateur Ubuntu Desktop
  8-supervision/     Étape 8 : SUPERVISION01, supervision Zabbix et agents
  9-siem/            Étape 9 : SIEM01, SIEM Wazuh 4.14, agents et règles de détection
  10-backup/         Étape 10 : BACKUP01, sauvegardes restic chiffrées
  11-nextcloud/      Étape 11 : PORTAIL01 et NEXTCLOUD01, accès externe des commerciaux
  12-ia/             Étape 12 : IA01, assistant local sur les documents, selon les droits
  tests/             Recette transverse (flux M3, annuaire M4, partages M5) et idempotence
mise.toml            Versions des outils et 46 tâches de pilotage
```

## Où lire la suite

- **Découvrir sans jargon** : [Accueil](docs/index.md) · [Au quotidien chez Vino Veritas](docs/quotidien.md) · [Architecture](docs/architecture.md) · [Glossaire](docs/glossaire.md)
- **Déployer le labo** : [Guide du labo](docs/labo/index.md) · [Mots de passe et accès](docs/labo/mots-de-passe.md) · [Commandes `mise`](docs/commandes.md)
- **Pipeline rapport & CI** : [Fabrication du rapport et CI](docs/rapport-et-ci.md)
