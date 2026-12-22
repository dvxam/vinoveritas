# Étape 9 — La détection d'attaques (SIEM01)

**SIEM01** rassemble les journaux de toutes les machines de Vino Veritas grâce à **Wazuh 4.14** et signale ce qui paraît suspect : un RIB fournisseur modifié, des mots de passe essayés en rafale, un poste qui tente de joindre un serveur interdit.

Il complète la supervision de l'[étape 8](etape-8-supervision.md) : Zabbix répond à **« est-ce que tout fonctionne ? »**, Wazuh à **« est-ce que quelqu'un fait quelque chose d'anormal ? »**.

!!! abstract "En bref"
    - **Rôle** : journaux centralisés hors des machines surveillées, et alertes de sécurité.
    - **Emplacement** : zone `SERVEURS` (VLAN 20, `10.50.20.30`), hors domaine.
    - **Risques traités** : fraude au RIB, fuite de données, vol de comptes, déplacement d'un attaquant dans le réseau.
    - **Déployer** : `mise run up siem` + `mise run siem:client` · **Console** : `mise run siem:web`

## Comment circulent les journaux

Un **agent** installé sur chaque machine envoie ses journaux à `SIEM01` sur un canal chiffré, sans ouvrir de port. Le pare-feu `FW01`, sans agent, envoie directement les siens.

```mermaid
flowchart LR
    agents["Agents Wazuh<br/>OVS · ADMIN01 · DC01<br/>FS01 · SUPERVISION01 · CLIENT01"]
    fw["FW01<br/>Journaux du pare-feu"]
    siem["SIEM01<br/>Serveur Wazuh"]
    admin["Zone ADMIN<br/>Console web HTTPS"]

    agents -- "Journaux chiffrés<br/>(TCP 1514, enrôlement 1515)" --> siem
    fw -- "Syslog<br/>(UDP 514)" --> siem
    admin -- "Consultation<br/>(HTTPS)" --> siem
```

### Ce qui déclenche une alerte

| Situation | Machine observée | Risque |
|---|---|---|
| Fichier fournisseur ou RIB modifié, renommé ou supprimé | `FS01` | Fraude au RIB (R12) |
| Accès refusé à un dossier sensible, suppressions en masse | `FS01` | Ransomware, fuite de données (R1, R4, R7) |
| Connexions bloquées par le pare-feu, surtout en rafale | `FW01` | Déplacement d'un attaquant, fuite de données (R2, R7) |
| Connexion bloquée entre deux serveurs de la même zone | Serveurs | Déplacement d'un attaquant (R2) |
| Mots de passe erronés en rafale, compte verrouillé | `DC01` | Vol de compte (R3) |
| Changement dans un groupe d'administration | `DC01` | Abus de privilèges (R5) |

## Déployer et utiliser

**Prérequis** : les étapes 1 à 8 doivent être en place. Si `DC01` a été déployé avant l'ajout de l'étape 9, relancer d'abord `mise run ansible dc` : il active l'audit des connexions et des changements d'annuaire.

```bash
mise run up siem       # Crée SIEM01, installe Wazuh, les agents (hors CLIENT01) et la preuve
mise run siem:client   # Ouvre F21, installe l'agent sur CLIENT01, puis referme F21
```

Autres commandes utiles :

```bash
mise run ssh siem01         # Ouvre une session SSH sur SIEM01
mise run forget-key siem01  # Oublie la clé SSH après recréation
```

### Ouvrir la console web Wazuh

```bash
mise run siem:web
```

Puis ouvrir [https://localhost:8444](https://localhost:8444) *(certificat auto-signé, `Ctrl-C` pour fermer le tunnel ; le port `8443` est celui de Zabbix)* :

- **Compte** : `admin`
- **Mot de passe** : généré automatiquement dans `infra/ansible/secrets/wazuh-admin-password` (affichable avec `mise run passwords`, voir [Mots de passe et accès](mots-de-passe.md#console-wazuh)).

### Essais de démonstration (pour la soutenance)

| Scénario | Action | Alerte attendue dans Wazuh |
|---|---|---|
| **Fraude au RIB** (R12) | Modifier ou renommer `Fournisseurs/RIB.xlsx` dans `\\fs01\Comptabilite` | Règle `100102` / `100103` (niveau 10) et événement d'intégrité `syscheck` |
| **Accès non autorisé** (R4, R7) | Tenter d'ouvrir `\\fs01\RH` avec `camille.petit` | Règle `100101` (niveau 6) |
| **Flux interdit par FW01** (R2, X3) | Depuis `CLIENT01` : `nc -zv 10.50.20.10 22`, ou plusieurs ports | Règle `100110` (niveau 5), puis `100111` (niveau 10) en rafale |
| **Déplacement entre serveurs** (R2, T21) | Depuis `FS01` : `nc -zv 10.50.20.10 22` | Règle `100120` (niveau 7) |
| **Force brute** (R3) | 5 mauvais mots de passe sur `sophie.morel` depuis `CLIENT01` | Règles `100131`, `100132` et `100133` (verrouillage, niveau 10) |
| **Groupe d'administration modifié** (R5) | Ajouter puis retirer un compte de test de `Domain Admins` sur `DC01` | Règle `100136` (niveau 10) |

### Ce qui est vérifié automatiquement

`mise run verify siem` (et `mise run proof siem`, qui enregistre `report/preuves/siem-verify.txt`) contrôle en lecture seule :

- les services, les ports ouverts, l'heure reçue de `DC01` et la santé de l'indexeur ;
- le refus des mots de passe par défaut et l'exigence d'un mot de passe à l'enrôlement des agents ;
- la syntaxe de la configuration et le déclenchement de chaque règle sur mesure (`wazuh-logtest`) ;
- l'état `Active` des agents *(si `CLIENT01` est éteint, son silence ne fait pas échouer le contrôle)*.

---

## Sous le capot (détails techniques)

??? info "Machine virtuelle — OpenTofu (`infra/9-siem/tofu/`)"
    - **VM `siem01`** (`siem.tf`, module `infra/modules/debian_vm`) : Debian 13, 4 vCPU, 8 Gio de RAM, disque 50 Gio.
    - **Réseau** : une seule carte sur `seg-siem` (VLAN 20, créé à l'étape 2), IP `10.50.20.30/24`, passerelle `FW01` (`10.50.20.1`), DNS = `DC01` (`10.50.20.10`).
    - **Déjà en place avant cette étape** : règles de FW01 (`F23`–`F26`, `packages.wazuh.com` dans `SORTIE_ADMIN`), envoi syslog de FW01 (`50-siem01.conf`), enregistrement DNS sur DC01 et `full_audit` sur FS01.

??? info "Serveur Wazuh et agents — Ansible (`infra/9-siem/ansible/`)"
    ```mermaid
    flowchart LR
        base["1. debian_base<br/>et heure de DC01"]
        stack["2. Wazuh 4.14<br/>indexer, manager,<br/>Filebeat, dashboard"]
        sec["3. Secrets<br/>et syslog de FW01"]
        rules["4. Décodeurs, règles<br/>et agent.conf"]
        agents["5. Installe<br/>les agents"]
        verify["6. Contrôles<br/>lecture seule"]

        base --> stack --> sec --> rules --> agents --> verify
    ```

    - **Serveur (`wazuh_server`)** :
        - installe la pile complète avec l'assistant officiel (`wazuh-install.sh -a -i` ; `-i` ignore la vérification de version d'OS sur Debian 13, après retrait de `software-properties-common`, supprimé de Debian 13) ;
        - synchronise l'horloge sur `DC01` (`chrony`) pour la corrélation chronologique ;
        - remplace le mot de passe d'`admin` par le secret local ;
        - impose un mot de passe partagé à l'enrôlement (`<use_password>yes</use_password>`, `/var/ossec/etc/authd.pass` en `0640` `root:wazuh`) ;
        - écoute en syslog UDP 514 pour `FW01` uniquement (`10.50.20.1`, flux **F26**) ;
        - déploie les décodeurs (`local_decoder.xml`), les règles (`local_rules.xml`) et la configuration centralisée des agents (`agent.conf`).
    - **Agents (`wazuh_agent`)** : dépôt officiel `https://packages.wazuh.com/4.x/apt/`, enrôlement sur TCP 1515, envoi chiffré (AES) sur TCP 1514, lecture native de `systemd-journald`, aucun port en écoute. La réponse active est désactivée pour ne pas bloquer l'administration du labo pendant les essais.
    - **Pare-feu local (`debian_base`)** : agents depuis le labo (`1514`, `1515/tcp`), console HTTPS (`443/tcp`) et SSH (`22/tcp`) depuis `ADMIN` (flux **F25**), syslog (`514/udp`) depuis `FW01`.
    - **Secrets générés** (hors Git dans `infra/ansible/secrets/`) : `wazuh-admin-password`, `wazuh-enrollment-password`.

??? info "Règles de détection sur mesure et surveillance d'intégrité"
    En plus des règles natives de Wazuh (SSH, `sudo`, PAM, intégrité système, inventaire et CIS/SCA) :

    | ID | Niveau | Source | Événement détecté | Risque |
    |---:|---:|---|---|---|
    | `100101` | 6 | FS01 (`smbd_audit`) | Accès refusé à un partage audité (`RH`, `Comptabilite`, `Commercial`) | R4, R7 |
    | `100102`, `100103` | 10 | FS01 (`smbd_audit`) | Modification, renommage ou suppression d'un fichier fournisseur / RIB dans `Comptabilite` | R12 |
    | `100104`, `100105` | 7 / 12 | FS01 (`smbd_audit`) | Suppression ou renommage sur un partage sensible ; alerte critique à partir de 10 en 60 s | R1, R7 |
    | `100110`, `100111` | 5 / 10 | FW01 (syslog F26) | Paquet bloqué par FW01 (`fw01 drop`) ; alerte à partir de 10 refus en 60 s depuis une même source | R2, R7 |
    | `100120`, `100121` | 7 / 10 | Serveurs (`local-drop:`) | Paquet bloqué par un pare-feu local à l'intérieur d'un VLAN ; alerte à partir de 8 en 60 s | R2 |
    | `100131`–`100133` | 6 / 10 | DC01 (`auth_audit.log`) | Échec d'authentification AD, rafale (5 en 120 s) ou verrouillage de compte | R3 |
    | `100135`, `100136` | 5 / 10 | DC01 (`dsdb_audit.log`) | Modification d'un objet AD ; alerte critique sur `Domain Admins` / groupes privilégiés | R5 |
    | `100141`, `100142`, `100143` | 6 / 10 / 10 | NEXTCLOUD01 (`acces-externe`) | Mot de passe refusé ; code refusé alors que le mot de passe était bon ; échecs répétés d'une même adresse | R16 |

    `agent.conf` active aussi la surveillance d'intégrité en temps réel (`syscheck`) sur `/etc/nftables.conf`, `/etc/ssh/sshd_config.d`, `/etc/samba/smb.conf` et `/srv/partages/Comptabilite` sur FS01, sans copier le contenu des fichiers confidentiels (D2) dans les alertes.

??? note "Code source et correspondance dans le rapport"
    - Dossier IaC : `infra/9-siem/` (`tofu/siem.tf`, `ansible/siem.yml`, rôles `wazuh_server` et `wazuh_agent`)
    - Rôles partagés : `infra/ansible/roles/{debian_base,ad_passwords}/`
    - Rapport : [Mission 7 — Journalisation](../rapport/mission-7.md) · [Annexe C — Flux F23 à F26](../rapport/annexe-c.md#tab-flux-ouverts)
