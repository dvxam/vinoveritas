# Rapport Typst, traçabilité et CI/CD

Le rapport est rédigé en **[Typst](https://typst.app)** dans `report/` : c'est la source unique de vérité. Les fichiers compilés sont placés dans `report/build/` (ignoré par Git).

- [Lire le rapport complet en ligne (MkDocs Material)](rapport/index.md)
- [Télécharger le dernier rapport PDF](https://dvxam.github.io/vinoveritas/rapport.pdf)

## Organisation et charte graphique

| Fichier | Rôle |
|---|---|
| `report/rapport_tp_windows.typ` | Métadonnées, mise en page globale, sommaire et inclusion des sections |
| `report/charte.typ` | Charte graphique : polices, palette (`#1B2A41`, `#2F5D8A`, `#5F6B7A`), tableaux, schémas, page de titre |
| `report/macros.typ` | Fonctions partagées (tableaux, badges de risque, `#capture()`, `#preuve()`) |
| `report/tracabilite.typ` | Génération automatique des tableaux depuis YAML et contrôles de cohérence |
| `report/sections/*.typ` | Une section par fichier (`synthese`, `contexte`, `mission1` à `mission8`, `annexes`) |
| `report/fonts/` | Polices embarquées **Source Sans 3** et **Source Code Pro** (Adobe, SIL OFL), passées par `--font-path fonts` |

!!! note "Export Markdown (`report:md`)"
    Typst ne disposant pas d'export Markdown natif, `mise run report:md` passe par son export HTML expérimental (`--features html`) puis par **Pandoc**. Le texte et les tableaux sortent proprement ; la mise en page des titres, de la table des matières et des schémas `cetz` reste optimisée pour le PDF.

## Données structurées et traçabilité (`report/data/`)

Les risques, mesures et tests ne sont jamais saisis en dur dans les sections : ils résident dans trois fichiers YAML consommés par `report/tracabilite.typ`.

| Fichier | Contenu |
|---|---|
| `report/data/risques.yaml` | Risques `R1`… : menace, actifs, vraisemblance et impact (situation constatée par l'audit, avant traitement) |
| `report/data/mesures.yaml` | Mesures par priorité : risques traités, actions et risque résiduel |
| `report/data/tests.yaml` | Tests par mission : commande, résultat attendu, statut (`ok`, `a-prouver`, `a-faire`, `ko`) et mesures vérifiées |

`tracabilite.typ` produit automatiquement la matrice des risques, le plan de traitement, les tableaux de tests des missions 3 à 5, le cahier de recette et la matrice de traçabilité de la mission 8 ainsi que l'avancement en synthèse.

La compilation échoue immédiatement en cas d'incohérence (identifiant en double, risque ou mesure inconnu, risque sans mesure hors risque accepté, statut inconnu). Avant le rendu final, la tâche suivante applique la règle stricte du sujet (*chaque mesure doit disposer d'au moins un test réussi*) :

```bash
mise run report:check
```

### Identifiants stables

| Préfixe | Signification | Origine |
|---|---|---|
| `A1`… | Actifs | Mission 1 |
| `D1`… | Données | Mission 1 |
| `M1`… | Menaces (`M1`–`M6` imposées par le sujet, `M7`–`M10` ajoutées) | Mission 1 |
| `R1`… | Risques (vraisemblance × impact) | Mission 1, `report/data/risques.yaml` |
| `F1`… / `X1`… | Flux autorisés / refusés | Mission 2 |
| `T1`… | Tests, numérotés par mission | `report/data/tests.yaml` |

## Captures et preuves

Typst ne permettant pas de tester l'existence d'un fichier sur disque, `mise run report:index` génère `report/build/fichiers.json` (appelé automatiquement par les autres tâches `report:*`). Toute ressource absente s'affiche dans le PDF sous la forme d'un encadré *« à compléter »*.

- **Captures** : images déposées dans `report/captures/` et incluses avec `#capture("fichier.png", [légende])`.
- **Preuves** : sorties brutes des contrôles Ansible en lecture seule, enregistrées dans `report/preuves/` et incluses avec `#preuve("fichier.txt", [légende])`.

```bash
# Générer une preuve d'étape
mise run host:proof       # -> report/preuves/host-verify.txt
mise run network:proof    # -> report/preuves/network-verify.txt
mise run firewall:proof   # -> report/preuves/firewall-verify.txt
mise run admin:proof      # -> report/preuves/admin-verify.txt
mise run dc:proof         # -> report/preuves/dc-verify.txt
mise run files:proof      # -> report/preuves/files-verify.txt
mise run client:up        # -> report/preuves/client-verify.txt (ouvre puis referme F21)

# Régénérer toutes les preuves du labo
mise run lab:proof
```

## Workflows GitHub Actions

| Workflow | Déclencheur | Rôle |
|---|---|---|
| `.github/workflows/report.yml` | Push / PR sur `report/**` ou `mise.toml`, manuel | Compile `rapport.pdf` et `rapport.md` et les dépose en artefact `rapport` |
| `.github/workflows/pages.yml` | Push sur `main` (`docs/**`, `mkdocs.yml`, `report/**`, `mise.toml`), manuel | Compile le rapport (PDF + export web MkDocs via `report/scripts/export_mkdocs.py`), construit le site (`--strict`) et publie sur GitHub Pages |
| `.github/workflows/wiki.yml` | Push sur `main` (`docs/**`), manuel | Synchronise les pages de `docs/` vers le GitHub Wiki (`Home.md`, `_Sidebar.md` et pages associées) |
| `.github/workflows/pr-title.yml` | Pull request | Vérifie que le titre de PR suit **Conventional Commits** |
| `.github/workflows/release.yml` | Push sur `main` | Calcule la version semver via `semantic-release`, met à jour `CHANGELOG.md`, crée le tag `vX.Y.Z` et publie la release avec le rapport PDF et Markdown |

## Versions et Conventional Commits

Les versions ([semver](https://semver.org/lang/fr/)), les tags, `CHANGELOG.md` et les releases GitHub sont entièrement gérés par **[semantic-release](https://semantic-release.gitbook.io/)** (`.releaserc.json`) à partir des messages de commit :

| Préfixe | Effet sur la version |
|---|---|
| `feat:` | Mineure (`1.1.0` → `1.2.0`) |
| `fix:`, `perf:` | Correctif (`1.1.0` → `1.1.1`) |
| `feat!:` ou `BREAKING CHANGE:` | Majeure (`1.1.0` → `2.0.0`) |
| `docs:`, `ci:`, `chore:`, `refactor:` | Aucun changement de version |

Une portée précise le domaine touché : `feat(report): …`, `feat(host): …`, `feat(network): …`, `feat(firewall): …`, `feat(dc): …`, `feat(files): …`, `feat(client): …`.

1. Les pull requests visent `main` et sont fusionnées par **squash** : le titre de la PR devient le commit analysé par `semantic-release`.
2. À chaque fusion sur `main` justifiant une version, `semantic-release` crée le tag `vX.Y.Z`, met à jour `CHANGELOG.md` (ne jamais modifier `CHANGELOG.md` ni les tags à la main) et attache `rapport-vX.Y.Z.pdf` et `rapport-vX.Y.Z.md` à la release.

!!! info "Réglages du dépôt GitHub (à faire une fois)"
    Dans *Settings → General → Pull Requests*, définir `main` comme branche par défaut et n'autoriser que le **squash merge** avec le titre de la PR comme message de commit. Si `main` est protégée, autoriser GitHub Actions à y pousser le commit de changelog.
