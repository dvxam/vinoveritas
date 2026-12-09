# Instructions pour les agents — vinoveritas

Dépôt unique du TP « Sécurisation d'une infrastructure Windows » (IRIS) : le rapport et le labo qui le met en œuvre. Il reprend, **étape par étape**, les dépôts `vinoveritas-book` (rapport) et `vinoveritas-lab` (labo sur serveur OVH).

## Règles

- **Migration progressive** : ne reprendre des anciens dépôts que l'étape demandée. Ne pas copier en bloc ; réécrire proprement ce qui est repris.
- **Langues** : documentation (README, journal, rapport) en français ; code, noms de ressources, variables, commentaires et messages de commit en anglais.
- **Jamais de commit au nom d'un agent** : ne jamais committer en tant que Claude, Copilot ou autre assistant. L'auteur et le committer sont l'utilisateur ; pas de ligne `Co-Authored-By`, `Claude-Session` ni aucune autre attribution à un agent dans les messages de commit et les descriptions de pull request.
- **Commits et titres de pull request en Conventional Commits** (`feat(report): …`, `fix(host): …`, `ci: …`) : semantic-release en tire la version semver, le tag et `CHANGELOG.md` à chaque fusion sur `main`. Ne jamais modifier `CHANGELOG.md` ni les tags à la main.
- **Labo sur Google Cloud**, projet `vinoveritas-1312`, région `europe-west9`. L'ancien serveur OVH n'est plus utilisé.
- **OpenTofu** (pas Terraform), état dans le bucket GCS `vinoveritas-1312-tofu-state`, un préfixe par dossier.
- **Dossiers numérotés** dans l'ordre de lancement (`infra/1-host`, puis les suivants). Dans chaque étape, `tofu/` pour les ressources créées par OpenTofu et `ansible/` pour la configuration à l'intérieur des machines.
- **mise** : versions des outils (`[tools]`) et commandes de chaque étape (`[tasks]`, nommées `<étape>:<action>`) dans `mise.toml`. Toute nouvelle commande d'étape y est ajoutée, et le README la cite par sa tâche.
- **Rien de sensible versionné** : `*.tfvars`, état, secrets Ansible restent hors Git.
- **Accès** : pas d'adresse publique ni de port ouvert sur Internet. SSH par IAP seulement ; le reste (libvirt, Ansible, consoles) passe par ce SSH.
- **Code peu commenté** : un commentaire seulement quand le code ne dit pas le pourquoi.
- **Contrôles** : chaque rôle Ansible a un `tasks/verify.yml` en lecture seule, lancé par un play marqué `verify` à la fin du playbook.
- **Rapport en Typst** (`report/`), document de référence : le contenu s'y travaille directement, en français (texte et commentaires). Les brouillons et le LaTeX de `vinoveritas-book` ne sont plus la source.
- **Risques, mesures et tests** dans `report/data/*.yaml`, jamais en tableau dans les sections : `report/tracabilite.typ` génère les tableaux et vérifie la cohérence. Les preuves du labo vont dans `report/preuves/`, enregistrées par une tâche mise.
- Ne rien inventer sur l'environnement réel : poser la question.

## Contexte fictif et identifiants

Ceux du rapport (`vinoveritas-book/CLAUDE.md`) : domaine `vinoveritas.local`, adressage `10.50.0.0/16`, VLAN 10 ADMIN, 20 SERVEURS, 30 POSTES, 40 SAUVEGARDE ; identifiants A, D, M, R, F/X stables.

Plages réservées, à ne pas chevaucher : `10.50.0.0/16` (labo), `192.168.206.0/24` (réseau nat libvirt), `10.10.0.0/24` (sous-réseau GCP de l'hôte).
