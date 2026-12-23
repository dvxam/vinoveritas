# Ansible partagé (`infra/ansible`)

Contient ce que plusieurs étapes partagent : inventaire, variables du labo, rôles réutilisables et plugin de preuve. Ce dossier ne se lance pas seul ; les playbooks de chaque étape s'y réfèrent.

**Documentation générale** : [docs/labo/index.md](../../docs/labo/index.md) · [docs/architecture.md](../../docs/architecture.md) · [Mots de passe et accès](../../docs/labo/mots-de-passe.md)

## Contenu

| Emplacement | Rôle |
|---|---|
| `inventory.yml` | Inventaire unique des machines (étapes 1 à 12), connecté via [`infra/ssh_config`](../ssh_config) |
| `group_vars/all.yml` | Adressage (`zones`, `ips`), comptes (`ad_users`), matrice (`shares`), chemins de secrets |
| `roles/debian_base/` | Mises à jour automatiques de sécurité, SSH par clé, pare-feu local |
| `roles/samba_dc/`, `ad_directory/` | Provisionnement Samba AD, DNS, NTP, audit JSON, OU, comptes et groupes AGDLP |
| `roles/ad_passwords/` | Génère localement les secrets aléatoires manquants (`Administrator`, volumes de `FS01` et `IA01`, Zabbix, Wazuh, sauvegardes) |
| `roles/file_server/` | Jonction au domaine, partages Samba, ACL POSIX, chiffrement SMB 3, audit |
| `roles/data_encryption/` | Volume LUKS2 déverrouillé par le TPM, avec une clé de secours (`FS01`, `IA01`) |
| `roles/cockpit/` | Installe Cockpit en écoute locale uniquement (`127.0.0.1:9090`, partagé entre hôte et `FS01`) |
| `callback_plugins/proof.py` | Callback activé par `mise run proof <step>` pour enregistrer `report/preuves/<step>-verify.txt` |
| `secrets/` *(hors Git)* | Mots de passe aléatoires générés au premier lancement (jamais écrasés s'ils existent) |
