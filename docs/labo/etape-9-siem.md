# Étape 9 — SIEM SIEM01 (`infra/9-siem`)

L'étape 9 crée **SIEM01**, une VM **Debian 13** hors domaine avec **Wazuh 4.14** (tout-en-un : indexer, manager, Filebeat et dashboard), installe l'agent Wazuh sur les machines du labo et collecte les journaux syslog de FW01. Elle met en œuvre la **journalisation centralisée et la détection** (mission 7).

## Conception technique

### VM (`infra/9-siem/tofu/`)

- **VM `siem01`** (module `infra/modules/debian_vm`) : 4 vCPU, 8 Gio de RAM, disque de 50 Gio, une carte sur `seg-siem` (VLAN 20) en `10.50.20.30/24`, passerelle FW01 (`10.50.20.1`), DNS = DC01 (`10.50.20.10`).
- Le segment `seg-siem`, les règles FW01 (`F23`–`F26`, `packages.wazuh.com` dans `SORTIE_ADMIN`), l'envoi syslog de FW01 (`50-siem01.conf`), l'enregistrement DNS sur DC01 et `full_audit` sur FS01 sont déjà en place depuis les étapes 2, 3, 5 et 6.

### Configuration Ansible (`infra/9-siem/ansible/`)

- **Serveur** (rôle `wazuh_server`) :
    - installe la pile complète par l'assistant officiel Wazuh `4.14` (`wazuh-install.sh -a -i`, `-i` ignorant la vérification de version d'OS sur Debian 13, après retrait de `software-properties-common` supprimé de Debian 13) ;
    - synchronise l'horloge sur DC01 (`chrony`) pour la corrélation chronologique ;
    - remplace le mot de passe `admin` par le secret local (`infra/ansible/secrets/wazuh-admin-password`) ;
    - impose un mot de passe partagé à l'enrôlement des agents (`<use_password>yes</use_password>` et `/var/ossec/etc/authd.pass`, 0640 `root:wazuh`) ;
    - écoute en syslog UDP 514 sur `10.50.20.30` pour FW01 uniquement (`10.50.20.1`, interface `serveurs` de FW01, flux **F26**) ;
    - déploie les décodeurs (`local_decoder.xml`), les règles de détection (`local_rules.xml`) et la configuration centralisée des agents (`agent.conf`).
- **Agents** (rôle `wazuh_agent`) : installés depuis le dépôt officiel `https://packages.wazuh.com/4.x/apt/` sur `OVS`, `ADMIN01`, `DC01`, `FS01`, `SUPERVISION01` et `CLIENT01` (FW01 passe par syslog F26). Chaque agent s'enrôle sur TCP 1515 grâce à `authd.pass`, envoie ses événements chiffrés (AES) sur TCP 1514, collecte `systemd-journald` nativement et n'écoute sur aucun port. La réponse active (`active-response`) est désactivée pour éviter de bloquer l'administration du labo pendant les essais.
- **Pare-feu local** (`debian_base`) : agents depuis le labo (`1514`, `1515/tcp`), console HTTPS (`443/tcp`) et SSH (`22/tcp`) depuis ADMIN, syslog (`514/udp`) depuis FW01 (`10.50.20.1`).

### Collecte et règles de détection

En plus des règles natives de Wazuh (SSH, `sudo`, PAM, intégrité système, inventaire et CIS/SCA), des règles dédiées couvrent les risques de la mission 1 :

| ID | Niveau | Source | Événement détecté | Risque |
|---:|---:|---|---|---|
| `100101` | 6 | FS01 (`smbd_audit`) | Accès refusé à un partage audité (`RH`, `Comptabilite`, `Commercial`) | R4, R7 |
| `100102`, `100103` | 10 | FS01 (`smbd_audit`) | Modification, renommage ou suppression d'un fichier fournisseur / RIB dans `Comptabilite` | R12 |
| `100104`, `100105` | 7 / 12 | FS01 (`smbd_audit`) | Suppression ou renommage sur un partage sensible ; alerte critique à partir de 10 en 60 s | R1, R7 |
| `100110`, `100111` | 5 / 10 | FW01 (syslog F26) | Paquet bloqué par FW01 (`fw01 drop`) ; alerte à partir de 10 refus en 60 s depuis une même source | R2, R7 |
| `100120`, `100121` | 7 / 10 | Serveurs (`local-drop:`) | Paquet bloqué par un pare-feu local à l'intérieur d'un VLAN ; alerte à partir de 8 en 60 s | R2 |
| `100131`–`100133` | 6 / 10 | DC01 (`auth_audit.log`) | Échec d'authentification AD, rafale (5 en 120 s) ou verrouillage de compte | R3 |
| `100135`, `100136` | 5 / 10 | DC01 (`dsdb_audit.log`) | Modification d'un objet AD ; alerte critique sur `Domain Admins` / groupes privilégiés | R5 |

La configuration centralisée (`agent.conf`) active en plus la surveillance d'intégrité temps réel (`syscheck`) sur `/etc/nftables.conf`, `/etc/ssh/sshd_config.d`, `/etc/samba/smb.conf` et `/srv/partages/Comptabilite` sur FS01 (sans copier le contenu des fichiers confidentiels D2 dans les alertes).

## Déploiement

L'audit JSON de Samba AD sur DC01 (`auth_json_audit` et `dsdb_json_audit`) a été ajouté à l'étape 5 : relancer `dc:ansible` d'abord si DC01 était déjà déployé.

```bash
mise run dc:ansible

mise run siem:up
mise run siem:client   # CLIENT01 : ouvre F21, puis la referme
```

Les secrets (`wazuh-admin-password`, `wazuh-enrollment-password`) sont créés au premier lancement dans `infra/ansible/secrets/`, hors Git : [Mots de passe et accès](mots-de-passe.md).

## Ouvrir la console

```bash
mise run siem:web
```

Puis ouvrir `https://localhost:8444` (le port `8443` est déjà utilisé par Zabbix) : compte `admin`, mot de passe dans `infra/ansible/secrets/wazuh-admin-password`. Le navigateur signale le certificat auto-signé généré par l'assistant Wazuh.

## Essais à montrer (mission 7)

| Scénario | Action | Alerte attendue |
|---|---|---|
| Fraude au RIB (R12) | Modifier ou renommer un fichier `Fournisseurs/RIB.xlsx` dans `\\fs01\Comptabilite` | Règle `100102` / `100103` (niveau 10) + événement FIM `syscheck` |
| Accès non autorisé (R4, R7) | Tenter d'ouvrir `\\fs01\RH` avec `camille.petit` | Règle `100101` (niveau 6) |
| Flux interdit par FW01 (R2, X3) | Depuis CLIENT01 : `nc -zv 10.50.20.10 22` (ou plusieurs ports) | Règle `100110` (niveau 5), puis `100111` (niveau 10) en rafale |
| Mouvement latéral VLAN 20 (R2, T21) | Depuis FS01 : `nc -zv 10.50.20.10 22` | Règle `100120` (niveau 7) |
| Force brute AD (R3) | 5 mauvais mots de passe sur `sophie.morel` depuis CLIENT01 | Règles `100131`, `100132` et `100133` (verrouillage, niveau 10) |
| Changement de groupe admin (R5) | Ajouter puis retirer un compte test de `Domain Admins` sur DC01 | Règle `100136` (niveau 10) |

## Contrôles et preuves

Les `tasks/verify.yml` vérifient en lecture seule les services, les ports ouverts (dashboard HTTPS 443, agents 1514/1515, syslog 514/udp, indexer local 9200), l'heure DC01, l'exigence de mot de passe d'enrôlement, le refus des mots de passe par défaut, la santé de l'indexer, la validation syntaxique (`wazuh-analysisd -t`, `verify-agent-conf`), le déclenchement de chaque règle sur mesure via `wazuh-logtest` et l'état `Active` des agents. CLIENT01 peut être éteint : son silence ne fait pas échouer le contrôle.

```bash
mise run siem:verify

# Contrôles + enregistrement dans report/preuves/siem-verify.txt
mise run siem:proof
```
