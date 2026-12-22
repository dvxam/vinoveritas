# Fabrication du rapport, preuves et CI/CD

Le rapport du TP est rédigé en **[Typst](https://typst.app)** dans `report/` : c'est la source unique pour le livrable d'examen. À chaque mise à jour de la branche `main`, GitHub Actions compile automatiquement le PDF, exporte le rapport dans ce site web et publie une nouvelle version si nécessaire.

- [Lire le rapport complet en ligne](rapport/index.md)
- [Télécharger le dernier rapport PDF](https://dvxam.github.io/vinoveritas/rapport.pdf)

---

## Une seule source pour le rapport, deux formats de sortie

```mermaid
flowchart LR
    src["report/<br/>Typst + data/*.yaml + preuves"]
    pdf["rapport.pdf<br/>(livrable PDF & Release)"]
    web["docs/rapport/*.md<br/>(export_mkdocs.py)"]
    site["Site MkDocs Material<br/>(GitHub Pages)"]

    src -- "mise run report:pdf" --> pdf
    src -- "mise run docs:report" --> web --> site
```

- **Le rapport (`report/`)** porte l'analyse de risques, les choix d'architecture, les matrices et les preuves de conformité (Missions 1 à 8).
- **La documentation (`docs/`)** porte la présentation vulgarisée et le guide pratique du labo (étapes 1 à 9), sans recopier les matrices du rapport.

---

## Traçabilité automatique (`report/data/`)

Les risques, mesures et tests ne sont jamais saisis à la main dans les chapitres : ils vivent dans trois fichiers YAML lus par `report/tracabilite.typ`.

| Fichier | Contenu |
|---|---|
| `report/data/risques.yaml` | Risques `R1`… : menace, actifs, vraisemblance et impact (avant traitement) |
| `report/data/mesures.yaml` | Mesures par priorité : risques traités, actions et risque résiduel |
| `report/data/tests.yaml` | Tests par mission : commande, résultat attendu, statut (`ok`, `a-prouver`, `a-faire`, `ko`) et mesures vérifiées |

La compilation échoue immédiatement si une donnée est incohérente (identifiant en double, risque inconnu, risque sans mesure hors risque accepté). Avant un rendu final, la vérification stricte vérifie qu'aucune mesure n'est restée sans test réussi :

```bash
mise run report:check
```

### Preuves automatisées et captures

Chaque étape du labo dispose de contrôles Ansible en lecture seule (`tasks/verify.yml`) dont la sortie est enregistrée dans `report/preuves/` via le callback `proof.py` :

```bash
# Générer la preuve d'une étape (host, network, firewall, admin, dc, files, supervision, siem)
mise run proof firewall    # -> report/preuves/firewall-verify.txt
mise run proof supervision # -> report/preuves/supervision-verify.txt

# Pour CLIENT01 (ouvre puis referme F21 automatiquement)
mise run up client         # -> report/preuves/client-verify.txt

# Régénérer les preuves des étapes 1 à 6, 8 et 9 d'un coup
mise run lab:proof

# Recette transverse entre machines
mise run lab:test-proof    # -> report/preuves/recette-verify.txt
```

Les images sont déposées dans `report/captures/` et incluses avec `#capture("fichier.png", [légende])` ; les sorties texte avec `#preuve("fichier.txt", [légende])`. `mise run report:index` liste automatiquement les fichiers présents (`report/build/fichiers.json`) pour afficher un encadré *« à compléter »* sur toute pièce manquante.

---

## Workflows GitHub Actions et versions

| Workflow | Déclencheur | Rôle |
|---|---|---|
| `.github/workflows/report.yml` | Push / PR sur `report/**` ou `mise.toml`, manuel | Compile `rapport.pdf` et `rapport.md` en artefact |
| `.github/workflows/pages.yml` | Push sur `main` (`docs/**`, `mkdocs.yml`, `report/**`, `mise.toml`), manuel | Compile le PDF, exporte le rapport web (`export_mkdocs.py`), construit MkDocs (`--strict`) et déploie GitHub Pages |
| `.github/workflows/pr-title.yml` | Pull request | Vérifie que le titre suit **Conventional Commits** |
| `.github/workflows/release.yml` | Push sur `main` | Calcule la version semver via `semantic-release`, met à jour `CHANGELOG.md`, crée le tag `vX.Y.Z` et publie la release avec le PDF et le Markdown |

### Conventional Commits et releases automatiques

Les pull requests visent `main` et sont fusionnées par **squash** : leur titre devient le message de commit lu par `semantic-release` (ne jamais modifier `CHANGELOG.md` ni les tags à la main).

| Préfixe | Effet sur la version |
|---|---|
| `feat:` | Version mineure (`1.1.0` → `1.2.0`) |
| `fix:`, `perf:` | Correctif (`1.1.0` → `1.1.1`) |
| `feat!:` ou `BREAKING CHANGE:` | Version majeure (`1.1.0` → `2.0.0`) |
| `docs:`, `ci:`, `chore:`, `refactor:` | Aucun changement de version |

Portées courantes : `report`, `host`, `network`, `firewall`, `admin`, `dc`, `files`, `client`, `supervision`, `siem`, `docs`, `ci`.

---

## Sous le capot — Fichiers Typst et identifiants

??? info "Organisation du dossier `report/` et charte graphique"
    | Fichier | Rôle |
    |---|---|
    | `report/rapport_tp_windows.typ` | Métadonnées, mise en page globale, sommaire et inclusion des sections |
    | `report/charte.typ` | Charte graphique : polices, palette (`#1B2A41`, `#2F5D8A`, `#5F6B7A`), tableaux, schémas, page de titre |
    | `report/macros.typ` | Fonctions partagées (tableaux, badges de risque, `#capture()`, `#preuve()`) |
    | `report/tracabilite.typ` | Génération automatique des tableaux depuis YAML et contrôles de cohérence |
    | `report/sections/*.typ` | Une section par fichier (`synthese`, `contexte`, `mission1` à `mission8`, `annexes`) |
    | `report/fonts/` | Polices embarquées **Source Sans 3** et **Source Code Pro** (passées par `--font-path fonts`) |
    | `report/scripts/export_mkdocs.py` | Convertit `report/build/rapport.html` en pages Markdown multi-chapitres sous `docs/rapport/` (non versionné) |

    *Note sur `mise run report:md` : Typst n'exportant pas nativement en Markdown, la tâche passe par `--features html` puis **Pandoc**. Le rendu visuel de référence reste le PDF et l'export web `docs:report`.*

??? info "Table des identifiants stables du rapport"
    | Préfixe | Signification | Origine |
    |---|---|---|
    | `A1`… | Actifs | Mission 1 |
    | `D1`… | Données | Mission 1 |
    | `M1`… | Menaces (`M1`–`M6` imposées par le sujet, `M7`–`M10` ajoutées) | Mission 1 |
    | `R1`… | Risques (vraisemblance × impact) | Mission 1, `report/data/risques.yaml` |
    | `F1`… / `X1`… | Flux autorisés / refusés | Mission 2 |
    | `T1`… | Tests, numérotés par mission | `report/data/tests.yaml` |

??? info "Réglages GitHub recommandés (une seule fois)"
    Dans *Settings → General → Pull Requests*, définir `main` comme branche par défaut et n'autoriser que le **squash merge** avec le titre de la PR comme message de commit. Si `main` est protégée, autoriser GitHub Actions à y pousser le commit de changelog.
