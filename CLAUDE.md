# Instructions pour Claude — vinoveritas

Dépôt unique du TP « Sécurisation d'une infrastructure Windows » (IRIS) : le rapport et le labo qui le met en œuvre. Il reprend, **étape par étape**, les dépôts `vinoveritas-book` (rapport) et `vinoveritas-lab` (labo sur serveur OVH).

## Règles

- **Migration progressive** : ne reprendre des anciens dépôts que l'étape demandée. Ne pas copier en bloc ; réécrire proprement ce qui est repris.
- **Langues** : documentation (README, journal, rapport) en français ; code, noms de ressources, variables, commentaires et messages de commit en anglais.
- **Labo sur Google Cloud**, projet `vinoveritas-1312`, région `europe-west9`. L'ancien serveur OVH n'est plus utilisé.
- **OpenTofu** (pas Terraform), état dans le bucket GCS `vinoveritas-1312-tofu-state`, un préfixe par dossier.
- **Dossiers numérotés** dans l'ordre de lancement (`infra/1-host`, puis les suivants). Dans chaque étape, `tofu/` pour les ressources créées par OpenTofu et `ansible/` pour la configuration à l'intérieur des machines.
- **Rien de sensible versionné** : `*.tfvars`, état, secrets Ansible restent hors Git.
- **Accès** : pas d'adresse publique ni de port ouvert sur Internet. Tailscale pour l'administration, SSH par IAP en secours. Secrets (clé Tailscale…) dans Secret Manager, jamais dans le code ni l'état.
- Ne rien inventer sur l'environnement réel : poser la question.

## Contexte fictif et identifiants

Ceux du rapport (`vinoveritas-book/CLAUDE.md`) : domaine `vinoveritas.local`, adressage `10.50.0.0/16`, VLAN 10 ADMIN, 20 SERVEURS, 30 POSTES, 40 SAUVEGARDE ; identifiants A, D, M, R, F/X stables.

Plages réservées, à ne pas chevaucher : `10.50.0.0/16` (labo), `100.64.0.0/10` (Tailscale), `192.168.206.0/24` (réseau nat libvirt), `10.10.0.0/24` (sous-réseau GCP de l'hôte).
