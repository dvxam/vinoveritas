# Étape 8 — La supervision (SUPERVISION01)

**SUPERVISION01** surveille en continu l'état de toutes les machines de Vino Veritas grâce à **Zabbix 7.0 LTS**. Dès qu'un serveur ne répond plus, qu'un service essentiel s'arrête ou qu'un disque approche de la saturation, une alerte apparaît dans la console.

La supervision répond à une question simple : **est-ce que tout fonctionne ?** Repérer une tentative d'attaque ou une modification suspecte reste le rôle du serveur de journaux (`SIEM01`, Wazuh).

!!! abstract "En bref"
    - **Rôle** : supervision de la disponibilité (machines, services, ports critiques, espace disque).
    - **Emplacement** : zone `SERVEURS` (VLAN 20, `10.50.20.40`), hors domaine.
    - **Sécurité des remontées** : agents en mode actif chiffré — les agents contactent le serveur, aucun port n'est ouvert sur les autres machines.
    - **Déployer** : `mise run up supervision` + `mise run supervision:client` · **Console** : `mise run supervision:web`

## Comment circulent les mesures

Pour ne pas fragiliser les autres zones, ce sont toujours les **agents** qui prennent l'initiative de contacter `SUPERVISION01` sur un canal chiffré : le serveur de supervision n'ouvre aucune connexion vers les postes ni vers le pare-feu.

```mermaid
flowchart LR
    agents["Agents Zabbix<br/>FW01 · OVS · ADMIN01<br/>DC01 · FS01 · CLIENT01"]
    zabbix["SUPERVISION01<br/>Serveur Zabbix"]
    admin["Zone ADMIN<br/>Console web HTTPS"]

    agents -- "Remontées chiffrées<br/>(TCP 10051, clé PSK)" --> zabbix
    admin -- "Consultation<br/>(HTTPS)" --> zabbix
```

### Alertes configurées

| Situation | Déclenchement de l'alerte |
|---|---|
| **Machine muette** | L'agent ne donne plus signe de vie (compter 4 à 5 minutes) |
| **Service arrêté ou port fermé** | Deux contrôles consécutifs en échec (toutes les 30 secondes) |
| **Disque presque plein** | Plus de 80 % pendant 5 minutes (alerte), plus de 90 % (critique) |

*(Les alertes s'affichent dans la console web. **À compléter** : l'envoi par courriel, qui nécessite un relais SMTP absent de la maquette.)*

## Déployer et utiliser

**Prérequis** : les étapes 1 à 7 doivent être en place (si vous ajoutez l'étape 8 à un ancien labo, relancer d'abord `mise run up network`, `mise run ansible firewall` et `mise run ansible dc` ; `apply network` redémarre brièvement la VM `OVS`).

```bash
mise run up supervision       # Crée SUPERVISION01, installe Zabbix, les agents (hors CLIENT01) et la preuve
mise run supervision:client   # Ouvre F21, installe l'agent sur CLIENT01, puis referme F21
```

Autres commandes utiles :

```bash
mise run ssh supervision01         # Ouvre une session SSH sur SUPERVISION01
mise run forget-key supervision01  # Oublie la clé SSH après recréation
```

### Ouvrir la console web Zabbix

```bash
mise run supervision:web
```

Puis ouvrir [https://localhost:8443](https://localhost:8443) *(certificat auto-signé, `Ctrl-C` pour fermer le tunnel)* :

- **Compte** : `Admin`
- **Mot de passe** : généré automatiquement dans `infra/ansible/secrets/zabbix-admin-password` (affichable avec `mise run passwords`, voir [Mots de passe et accès](mots-de-passe.md#console-zabbix)).

### Essais de démonstration (pour la soutenance)

| Scénario | Action | Résultat attendu dans Zabbix |
|---|---|---|
| **Service arrêté** | `mise run ssh fs01 sudo systemctl stop smbd`, puis `start` | Alertes *« Service smbd arrêté »* et *« SMB (445) ne répond plus »*, refermées au redémarrage |
| **Machine éteinte** | Arrêter `CLIENT01` depuis Cockpit | Alerte *« Active checks are not available »* après 4 à 5 minutes |
| **Disque presque plein** | `sudo fallocate -l <taille> /var/tmp/essai` sur `FS01`, puis `rm` | Alerte *« Space is low »* après 5 minutes |

### Ce qui est vérifié automatiquement

`mise run verify supervision` (et `mise run proof supervision`, enregistrée en [Annexe B](../rapport/annexe-b.md)) contrôle en lecture seule :

- le bon état des services (Zabbix, PostgreSQL, Apache) et des ports ouverts ;
- le refus du mot de passe par défaut d'`Admin` ;
- le chiffrement PSK et la remontée active de chaque agent, sans erreur sur les contrôles de service *(si `CLIENT01` est éteint, son silence ne fait pas échouer le contrôle)*.

---

## Sous le capot (détails techniques)

??? info "Machine virtuelle — OpenTofu (`infra/8-supervision/tofu/`)"
    - **VM `supervision01`** (`supervision.tf`, module `infra/modules/debian_vm`) : Debian 13, 2 vCPU, 4 Gio de RAM, disque 30 Gio.
    - **Réseau** : une seule carte sur `seg-supervision` (VLAN 20, créé à l'étape 2), IP `10.50.20.40/24`, passerelle `FW01` (`10.50.20.1`), DNS = `DC01` (`10.50.20.10`).

??? info "Serveur Zabbix, agents actifs et ce qui est surveillé — Ansible (`infra/8-supervision/ansible/`)"
    ```mermaid
    flowchart LR
        base["1. debian_base"]
        db["2. PostgreSQL<br/>et schéma Zabbix"]
        web["3. Serveur Zabbix<br/>et console HTTPS"]
        decl["4. Déclare machines,<br/>contrôles et alertes"]
        agents["5. Installe les<br/>agents actifs (PSK)"]
        verify["6. Contrôles<br/>lecture seule"]

        base --> db --> web --> decl --> agents --> verify
    ```

    - **Serveur (`zabbix_server`)** : installé depuis le dépôt officiel Zabbix en HTTPS (flux **F10**, Debian 13 ne fournissant que l'agent), avec PostgreSQL local uniquement et console Apache HTTPS auto-signée réservée à la zone `ADMIN` (flux **F29**). Le tunnel `mise run supervision:web` rebondit sur `OVS` (en zone `ADMIN`) conformément à F29.
    - **Agents (`zabbix_agent`)** : paquet Debian/Ubuntu, configurés en **mode actif uniquement** (contactent `10.50.20.40:10051`, flux **F28**), sans aucun port d'écoute local. Chiffrement mutuel par clé partagée **PSK** (`zabbix-psk-seed` haché en SHA-256) ; le serveur refuse tout agent non chiffré.
    - **Secrets générés** (rôle `ad_passwords`, hors Git dans `infra/ansible/secrets/`) : `zabbix-admin-password`, `zabbix-db-password`, `zabbix-psk-seed`.
    - **Table `zabbix_server_hosts`** (`ansible/host_vars/supervision01.yml`), en plus du modèle Linux standard (CPU, mémoire, disques, réseau) :

    | Machine | Services surveillés | Ports testés |
    |---|---|---|
    | `FW01` | `nftables`, Kea, Unbound, chrony, rsyslog | — |
    | `OVS` | `ovsdb-server`, `ovs-vswitchd` | — |
    | `ADMIN01` | SSH | — |
    | `DC01` | `samba-ad-dc`, chrony | DNS, Kerberos, LDAP, SMB |
    | `FS01` | `smbd`, winbind, chrony | SMB |
    | `CLIENT01` | SSSD, ufw, chrony | — |
    | `SUPERVISION01` | Zabbix, PostgreSQL, Apache | — |

??? note "Code source et correspondance dans le rapport"
    - Dossier IaC : `infra/8-supervision/` (`tofu/supervision.tf`, `ansible/supervision.yml`, rôles `zabbix_server` et `zabbix_agent`)
    - Rôles partagés : `infra/ansible/roles/{debian_base,ad_passwords}/`
    - Rapport : [Annexe B — Preuves](../rapport/annexe-b.md) · [Annexe C — Flux F28/F29](../rapport/annexe-c.md#tab-flux-ouverts)
