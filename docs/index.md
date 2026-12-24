# Vino Veritas — Infrastructure sécurisée

**Vino Veritas** est un négociant en vins de 30 collaborateurs à Bordeaux (bureaux et chai sur un même site). Après un audit de sécurité défavorable, ce projet conçoit, déploie et vérifie une infrastructure informatique fiable et cloisonnée — documentée de bout en bout et reproductible par code.

## Ce qui change concrètement

| Constat de l'audit | Solution mise en place |
|---|---|
| Un compte partagé par toute la Comptabilité | Un **compte nominatif** par collaborateur, avec un mot de passe individuel |
| Tous les utilisateurs administrateurs de leur poste | Droits d'administration **retirés des postes** et réservés à une machine dédiée (`ADMIN01`) |
| Un NAS ouvert à tous, salaires et tarifs compris | **Un dossier par service** sur `FS01`, chiffré en transit, invisible pour qui n'y a pas droit |
| Réseau plat et pannes découvertes trop tard | **4 zones isolées** derrière un pare-feu (`FW01`) et une **supervision 24/7** (`SUPERVISION01`) |

<div class="vv-report-banner" markdown="1">
**Selon ce que vous cherchez**

- **Comprendre le projet sans jargon** → [Au quotidien chez Vino Veritas](quotidien.md) · [Architecture en un coup d'œil](architecture.md) · [Glossaire](glossaire.md)
- **Lire le rapport complet du TP** (analyse de risques, matrices, preuves) → [Rapport en ligne](rapport/index.md) · [Télécharger le PDF](https://dvxam.github.io/vinoveritas/rapport.pdf)
- **Déployer ou tester la maquette** (OpenTofu, Ansible, commandes `mise`) → [Guide du labo](labo/index.md) · [Commandes](commandes.md)

<div class="vv-report-actions" markdown="1">
[Lire le rapport en ligne](rapport/index.md){ .md-button .md-button--primary }
[Télécharger le rapport (PDF)](https://dvxam.github.io/vinoveritas/rapport.pdf){ .md-button }
[Voir le dépôt GitHub](https://github.com/dvxam/vinoveritas){ .md-button }
</div>
</div>

## Les enjeux de l'entreprise

Six services travaillent ensemble : **Direction**, **RH**, **Comptabilité**, **Informatique**, **Commercial** et **Logistique**. L'infrastructure répond à trois priorités :

- **Disponibilité** : en novembre–décembre (pic des fêtes), une panne durable bloquerait les commandes et les livraisons. La supervision repère vite un incident et le code permet de reconstruire un serveur rapidement.
- **Confidentialité** : les tarifs et le fichier clients sont sensibles face à la concurrence ; les dossiers RH et salaires sont protégés par le RGPD.
- **Intégrité** : les coordonnées bancaires fournisseurs (fraude au RIB) et les écritures comptables doivent rester fiables et tracées.

??? note "Cadre pédagogique et choix techniques (Linux à la place de Windows)"
    Ce dépôt réalise le TP **« Sécurisation d'une infrastructure Windows »** (IRIS, module *Administration serveur Windows*). Par choix de l'auteur, les composants Windows et pfSense prévus par le sujet sont remplacés par des équivalents libres (**Debian 13**, **Samba AD**, **nftables** et **Ubuntu Desktop**) tout en conservant le domaine Active Directory `vinoveritas.local`, les mêmes zones et les mêmes exigences de sécurité. L'écart et ses équivalences sont détaillés dans le rapport ([Contexte — Écart au sujet](rapport/contexte.md#ctx-ecart)).

## Explorer le projet

<div class="grid cards" markdown="1">

-   **Au quotidien chez Vino Veritas**

    ---

    Quatre scénarios concrets (connexion, partage de fichiers, alerte de panne, intervention IT) pour voir l'infrastructure du point de vue des équipes.

    [Voir le quotidien →](quotidien.md)

-   **Architecture en un coup d'œil**

    ---

    Les 4 zones de sécurité, le rôle de chaque machine, le plan d'adressage et le fonctionnement de la maquette cloud.

    [Explorer l'architecture →](architecture.md)

-   **Guide du labo (étapes 1 à 9)**

    ---

    Déploiement complet de l'hôte GCP jusqu'à la supervision Zabbix et la détection Wazuh, avec les contrôles automatiques de chaque étape.

    [Ouvrir le guide du labo →](labo/index.md)

-   **Mots de passe et accès**

    ---

    Quel compte utiliser sur chaque machine, où trouver les mots de passe générés et comment en réinitialiser un.

    [Consulter les accès →](labo/mots-de-passe.md)

-   **Commandes `mise`**

    ---

    Les commandes du quotidien et la référence complète des 41 tâches pour piloter le labo, le rapport et la documentation.

    [Consulter les commandes →](commandes.md)

-   **Fabrication du rapport & CI**

    ---

    Typst, traçabilité YAML, preuves automatiques, releases et publication sur GitHub Pages.

    [Découvrir le pipeline →](rapport-et-ci.md)

</div>

## Démarrage rapide (équipe technique)

Prérequis sur Mac : [mise](https://mise.jdx.dev), le [SDK gcloud](https://cloud.google.com/sdk/docs/install) authentifié sur le projet `vinoveritas-1312` et une clé SSH `~/.ssh/id_ed25519.pub` (détails dans le [Guide du labo](labo/index.md)).

```bash
mise install          # Installe opentofu, uv, ansible-core, typst et pandoc
mise run lab:up       # Déploie les étapes 1 à 10 dans l'ordre et génère les preuves
mise run report:pdf   # Compile le rapport PDF (report/build/rapport.pdf)
mise run docs:serve   # Prévisualise cette documentation en local
```

??? info "Sous le capot — Structure du dépôt"
    Chaque étape de `infra/` sépare la création des machines par OpenTofu (`tofu/`) de leur configuration système par Ansible (`ansible/`).

    ```text
    report/                      Rapport du TP en Typst (document de référence)
      rapport_tp_windows.typ     Mise en page, page de titre, inclusion des sections
      charte.typ, macros.typ     Charte graphique et fonctions partagées
      sections/                  Sections (synthèse, contexte, missions 1 à 8, annexes)
      data/                      Risques, mesures et tests en YAML (tracabilite.typ)
      captures/, preuves/        Captures d'écran et sorties des contrôles du labo
      scripts/export_mkdocs.py   Export automatique du rapport vers docs/rapport/
    infra/
      ssh_config                 Chaîne SSH unique (IAP → hôte → OVS → VM du labo)
      bin/lab                    Dispatcher des étapes (plan, apply, ansible, verify, proof, up, ssh)
      bin/lab-ssh                Client SSH basé sur infra/ssh_config
      bin/lab-passwords          Affiche les comptes et mots de passe du labo
      modules/debian_vm/         Module OpenTofu partagé (VM cloud-init Debian/Ubuntu)
      modules/windows_vm/        Module OpenTofu de WIN01 (VM vide, UEFI, Secure Boot, TPM 2.0)
      ansible/                   Inventaire, variables partagées (adressage, comptes, partages) et rôles communs
      1-host/                    Étape 1 : VM hôte KVM sur Google Cloud
      2-network/                 Étape 2 : réseaux libvirt isolés et commutateur Open vSwitch
      3-firewall/                Étape 3 : FW01, pare-feu et routeur (nftables, Kea, Unbound)
      4-admin/                   Étape 4 : ADMIN01, poste d'administration dédié
      5-dc/                      Étape 5 : DC01, annuaire Samba Active Directory
      6-files/                   Étape 6 : FS01, serveur de fichiers Samba chiffré
      7-client/                  Étape 7 : CLIENT01, poste collaborateur Ubuntu Desktop
      8-supervision/             Étape 8 : SUPERVISION01, serveur Zabbix et agents
      9-siem/                    Étape 9 : SIEM01, serveur Wazuh, agents et règles de détection
      10-backup/                 Étape 10 : BACKUP01, sauvegardes restic chiffrées
      11-windows/                Étape 11 : WIN01, poste Windows 11 installé à la main
      tests/                     Recette transverse (flux, annuaire, partages)
    docs/                        Sources Markdown de cette documentation (MkDocs Material)
    mise.toml                    Versions des outils et 41 tâches de pilotage
    ```
