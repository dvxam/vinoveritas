<!-- author: Thomas Bernard -->
# Inventaire des serveurs

**Mis à jour le :** 15/12/2026 par Thomas Bernard.

| Machine | Rôle | Système | Adresse | Zone |
|---|---|---|---|---|
| FW01 | Pare-feu et routeur | Debian 13 | 10.50.10.1 | ADMIN |
| ADMIN01 | Poste d'administration | Debian 13 | 10.50.10.10 | ADMIN |
| DC01 | Annuaire, DNS (Samba AD) | Debian 13 | 10.50.20.10 | SERVEURS |
| FS01 | Serveur de fichiers (Samba) | Debian 13 | 10.50.20.20 | SERVEURS |
| SIEM01 | Journaux et détection (Wazuh) | Debian 13 | 10.50.20.30 | SERVEURS |
| SUPERVISION01 | Supervision (Zabbix) | Debian 13 | 10.50.20.40 | SERVEURS |
| BACKUP01 | Sauvegardes (restic) | Debian 13 | 10.50.40.10 | SAUVEGARDE |

## Règles à retenir

- L'administration se fait en SSH depuis la zone ADMIN, avec un compte adm-.
- BACKUP01 n'est pas dans le domaine : un compte du domaine volé ne donne pas accès aux sauvegardes.
- Aucun mot de passe ne s'écrit dans ce dossier.
