# Étape 8 — Supervision SUPERVISION01 (`infra/8-supervision`)

L'étape 8 crée **SUPERVISION01**, une VM **Debian 13** hors domaine avec **Zabbix 7.0 LTS**, et installe un agent sur les machines du labo. Elle surveille la **disponibilité** ; la détection d'attaques revient au SIEM (SIEM01, Wazuh).

## Conception technique

### VM (`infra/8-supervision/tofu/`)

- **VM `supervision01`** (module `infra/modules/debian_vm`) : 2 vCPU, 4 Gio de RAM, disque de 30 Gio, une carte sur `seg-supervision` (VLAN 20) en `10.50.20.40/24`, passerelle FW01 (`10.50.20.1`), DNS = DC01 (`10.50.20.10`).

### Configuration Ansible (`infra/8-supervision/ansible/`)

- **Serveur** (rôle `zabbix_server`) : Zabbix, PostgreSQL (local seulement) et la console web sous Apache. Debian 13 ne fournit que l'agent : le serveur vient du dépôt officiel de Zabbix, en HTTPS (flux **F10**).
- **Console** : HTTPS seulement, certificat auto-signé, accessible depuis la zone ADMIN (flux **F29**). Le mot de passe par défaut d'`Admin` est remplacé au premier lancement.
- **Agents** (rôle `zabbix_agent`) : paquet de la distribution, en **mode actif** uniquement. L'agent contacte le serveur en TCP 10051 (flux **F28**) et n'écoute sur aucun port : SUPERVISION01 n'ouvre donc aucune connexion vers les autres zones.
- **Chiffrement** : les échanges entre agents et serveur sont chiffrés par une clé partagée (PSK) ; le serveur refuse un agent qui ne la connaît pas.
- **Pare-feu local** (`debian_base`) : agents depuis le labo, SSH et console depuis ADMIN.

### Machines et alertes

La table `zabbix_server_hosts` (`ansible/host_vars/supervision01.yml`) dit quoi surveiller, en plus du modèle Linux de Zabbix (processeur, mémoire, disques, réseau) :

| Machine | Services | Ports testés |
|---|---|---|
| FW01 | nftables, Kea, Unbound, chrony, rsyslog | — |
| OVS | `ovsdb-server`, `ovs-vswitchd` | — |
| ADMIN01 | SSH | — |
| DC01 | `samba-ad-dc`, chrony | DNS, Kerberos, LDAP, SMB |
| FS01 | `smbd`, winbind, chrony | SMB |
| CLIENT01 | SSSD, ufw, chrony | — |
| SUPERVISION01 | Zabbix, PostgreSQL, Apache | — |

| Alerte | Déclenchement |
|---|---|
| Machine muette | L'agent ne donne plus signe de vie : environ 2 minutes après que Zabbix l'a jugé indisponible |
| Service arrêté, port fermé | Deux contrôles de suite en échec (toutes les 30 secondes) |
| Disque presque plein | Plus de 80 % pendant 5 minutes (alerte), plus de 90 % (critique) |

Les alertes s'affichent dans la console. **À compléter** : l'envoi par courriel, qui demande un relais SMTP que le labo n'a pas.

## Déploiement

La nouvelle carte d'OVS, les flux F28 et F29 et l'enregistrement DNS modifient les étapes 2, 3 et 5 : les relancer d'abord. `network:apply` **arrête puis redémarre la VM OVS**, donc le réseau du labo est coupé un court moment.

```bash
mise run network:up
mise run firewall:ansible
mise run dc:ansible

mise run supervision:up
mise run supervision:client   # CLIENT01 : ouvre F21, puis la referme
```

Les secrets (`zabbix-admin-password`, `zabbix-db-password`, `zabbix-psk-seed`) sont créés au premier lancement dans `infra/ansible/secrets/`, hors Git : [Mots de passe et accès](mots-de-passe.md).

## Ouvrir la console

```bash
mise run supervision:web
```

Puis ouvrir `https://localhost:8443` : compte `Admin`, mot de passe dans `infra/ansible/secrets/zabbix-admin-password`. Le navigateur signale le certificat auto-signé.

## Essais à montrer

| Essai | Commande | Résultat attendu |
|---|---|---|
| Service arrêté | `sudo systemctl stop smbd` sur FS01, puis `start` | Alertes « Service smbd arrêté » et « SMB (445) ne répond plus », refermées au redémarrage |
| Machine éteinte | Arrêter CLIENT01 dans Cockpit | Alerte « Active checks are not available » |
| Disque plein | `sudo fallocate -l <taille> /var/tmp/essai` sur FS01, puis supprimer le fichier | Alerte « Space is low » après 5 minutes |

## Contrôles et preuves

Les `tasks/verify.yml` vérifient en lecture seule les services, les ports ouverts, le refus du mot de passe par défaut, le chiffrement et la remontée de chaque agent, et l'absence d'erreur dans les contrôles de service. CLIENT01 peut être éteint : son silence ne fait pas échouer le contrôle.

```bash
mise run supervision:verify

# Contrôles + enregistrement dans report/preuves/supervision-verify.txt
mise run supervision:proof
```
