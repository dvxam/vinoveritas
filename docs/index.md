# Vino Veritas — Infrastructure sécurisée

Dépôt unique du TP **« Sécurisation d'une infrastructure Windows »** (IRIS, module *Administration serveur Windows*) : le rapport rédigé en Typst (`report/`) et le labo d'infrastructure as code qui le met en œuvre (`infra/`).

Il reprend, étape par étape, deux anciens dépôts qui ne sont plus la source :

- `vinoveritas-book` : le rapport (brouillons Markdown, LaTeX, Typst) ;
- `vinoveritas-lab` : le labo OpenTofu / Ansible qui tournait sur un serveur dédié OVH.

Le labo tourne désormais sur **Google Cloud** (projet `vinoveritas-1312`, région `europe-west9`) : une VM hôte Debian 13 avec virtualisation imbriquée, qui exécute KVM/libvirt comme le faisait le serveur OVH.

!!! warning "Écart au sujet"
    Le sujet prévoit pfSense, Windows Server 2022 et Windows 11. L'auteur a choisi de les remplacer par **FW01** (Debian 13, nftables), **Samba AD** sur DC01, **Samba** sur FS01 (Debian 13) et **Ubuntu Desktop** sur CLIENT01. Cet écart et ses conséquences sont expliqués dans le rapport ; le suivi de la migration est dans [Plan de migration](plan-migration-linux.md).

<div class="vv-report-banner" markdown="1">
**Rapport complet du TP**

Le document de référence (analyse de risques, architecture réseau, annuaire Samba AD, serveur de fichiers, sauvegardes, supervision SIEM et cahier de recette) est compilé automatiquement à chaque mise à jour de `main`.

<div class="vv-report-actions" markdown="1">
[Lire le rapport en ligne](rapport/index.md){ .md-button .md-button--primary }
[Télécharger le rapport (PDF)](https://dvxam.github.io/vinoveritas/rapport.pdf){ .md-button }
[Voir le dépôt GitHub](https://github.com/dvxam/vinoveritas){ .md-button }
</div>
</div>

## Contexte retenu

**Vino Veritas** est un négociant en vins à Bordeaux de 30 collaborateurs sur un site unique (bureaux + chai), organisé en six services : Direction, RH, Comptabilité, Informatique, Commercial et Logistique.

- **Enjeux métier** : disponibilité en période de pic (**novembre–décembre**), confidentialité du fichier clients / tarifs et des données RH, intégrité face à la fraude au RIB.
- **Point de départ** : un audit défavorable (comptes partagés, utilisateurs administrateurs locaux, NAS ouvert à tous, sauvegarde USB jamais testée).
- **Cible technique** : domaine `vinoveritas.local` (Samba AD), adressage `10.50.0.0/16` segmenté en quatre VLAN (`ADMIN`, `SERVEURS`, `POSTES`, `SAUVEGARDE`), pare-feu **FW01** (Debian 13, nftables), commutateur Open vSwitch, **Debian 13** partout (`DC01` et `FS01` sous Samba, `ADMIN01`, `BACKUP01`, `SIEM01`, VM OVS), sauf le poste `CLIENT01` sous **Ubuntu Desktop**.

## Parcours de la documentation

<div class="grid cards" markdown="1">

-   **Architecture globale**

    ---

    Vue d'ensemble GCP, KVM/libvirt, Open vSwitch, FW01, plan d'adressage `10.50.0.0/16` et chaîne d'accès sécurisée par IAP.

    [Explorer l'architecture →](architecture.md)

-   **Étape 1 — Hôte GCP**

    ---

    Prérequis Mac, création de `lab-vm-host` (OpenTofu), configuration KVM/libvirt/Cockpit (Ansible), gestion des coûts et des accès.

    [Déployer l'étape 1 →](labo/etape-1-host.md)

-   **Étape 2 — Réseaux et OVS**

    ---

    Réseau `nat`, segments isolés libvirt, pool `lab` et VM Open vSwitch configurée en trunk 802.1Q et ports d'accès.

    [Déployer l'étape 2 →](labo/etape-2-network.md)

-   **Étape 3 — Pare-feu FW01**

    ---

    VM Debian 13 dont cloud-init pose le réseau (WAN, trunk, VLAN), puis nftables, DHCP Kea, DNS Unbound, NTP et journaux par Ansible ; règles temporaires F21 et F22.

    [Déployer l'étape 3 →](labo/etape-3-firewall.md)

-   **Étape 4 — ADMIN01**

    ---

    Poste d'administration Debian hors domaine, seul autorisé à administrer : APT en HTTPS, outils, SSH durci.

    [Déployer l'étape 4 →](labo/etape-4-admin.md)

-   **Étape 5 — DC01 (Samba AD)**

    ---

    Contrôleur du domaine `vinoveritas.local` : provisionnement Samba AD, DNS, NTP, OU, comptes nominatifs et d'administration, groupes AGDLP.

    [Déployer l'étape 5 →](labo/etape-5-dc.md)

-   **Étape 6 — FS01 (Samba)**

    ---

    Serveur de fichiers membre du domaine : un partage par service, ACL selon la matrice, SMB 3 chiffré, audit des accès.

    [Déployer l'étape 6 →](labo/etape-6-files.md)

-   **Étape 7 — CLIENT01 (Ubuntu)**

    ---

    Poste Ubuntu Desktop joint au domaine (realmd, SSSD), sans droits d'administration pour les utilisateurs, configuré pendant l'ouverture de F21.

    [Déployer l'étape 7 →](labo/etape-7-client.md)

-   **Référence des commandes**

    ---

    Toutes les tâches `mise` pour piloter le labo, générer les preuves, compiler le rapport et prévisualiser la documentation.

    [Consulter les commandes →](commandes.md)

-   **Rapport & CI/CD**

    ---

    Typst, charte graphique, données YAML de traçabilité, captures/preuves, Conventional Commits et workflows GitHub Actions.

    [Découvrir le rapport et la CI →](rapport-et-ci.md)

</div>

## Structure du dépôt

Chaque étape de `infra/` sépare les ressources créées par OpenTofu (`tofu/`) de la configuration système appliquée par Ansible (`ansible/`).

```text
report/                      Rapport du TP en Typst (document de référence)
  rapport_tp_windows.typ     Mise en page, page de titre, inclusion des sections
  charte.typ, macros.typ     Charte graphique et fonctions partagées
  sections/                  Une section par fichier (contexte, mission1 à mission8, synthèse, annexes)
  data/                      Risques, mesures et tests en YAML (tracabilite.typ)
  captures/, preuves/        Captures d'écran et sorties des contrôles du labo
infra/
  bin/lab-ssh                SSH par IAP (options centralisées dans mise.toml)
  modules/                   Modules OpenTofu partagés (debian_vm)
  ansible/                   Inventaire, variables (adressage, comptes, partages) et rôles partagés
  1-host/                    Étape 1 : VM hôte KVM sur GCP (tofu/, ansible/)
  2-network/                 Étape 2 : réseaux libvirt et VM Open vSwitch (tofu/, ansible/)
  3-firewall/                Étape 3 : FW01, pare-feu Debian (nftables, Kea, Unbound) (tofu/, ansible/)
  4-admin/                   Étape 4 : ADMIN01, poste d'administration (tofu/, ansible/)
  5-dc/                      Étape 5 : DC01, Samba AD DC (tofu/, ansible/)
  6-files/                   Étape 6 : FS01, serveur de fichiers Samba (tofu/, ansible/)
  7-client/                  Étape 7 : CLIENT01, Ubuntu Desktop joint au domaine (tofu/, ansible/)
docs/                        Documentation technique MkDocs Material
mise.toml                    Versions des outils et tâches de chaque étape
```

## Démarrage rapide

```bash
# Installer les outils fixés dans mise.toml (opentofu, uv, ansible-core, typst, pandoc)
mise install

# Déployer tout le labo étape par étape (avec validation des plans OpenTofu)
mise run lab:up

# Compiler le rapport PDF en local (sortie dans report/build/rapport.pdf)
mise run report:pdf

# Prévisualiser cette documentation en local
mise run docs:serve
```
