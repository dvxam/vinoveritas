# Étape 11 — L'accès externe (PORTAIL01 et NEXTCLOUD01)

Les commerciaux en tournée consultent leurs dossiers et les factures de leurs clients depuis leur téléphone ou un navigateur, avec **Nextcloud**. Deux machines s'en chargent, dans une zone à part, la **DMZ** : si l'une d'elles est piratée, l'attaquant n'est pas encore dans l'entreprise.

!!! abstract "En bref"
    - **Rôle** : `PORTAIL01` reçoit les connexions venues d'Internet ; `NEXTCLOUD01` montre les partages `Commercial`, `FacturesClients` et `Commun` de `FS01`, **en lecture seule**.
    - **Emplacement** : zone `DMZ` (VLAN 60, `10.50.60.10` et `10.50.60.20`), hors domaine.
    - **Qui peut entrer** : les comptes du service Commercial, avec leur mot de passe habituel et un code TOTP.
    - **Risque traité** : compte volé utilisé depuis l'extérieur, R16 ([Mission 2 — Accès distant](../rapport/mission-2.md#m2-portail), [Mission 4 — Étude MFA](../rapport/mission-4.md#m4-mfa)).
    - **Déployer** : `mise run up nextcloud` + `mise run nextcloud:agents` · **Ouvrir** : `mise run nextcloud:web` · **Android** : `mise run nextcloud:android`

## Le chemin d'une connexion

```mermaid
flowchart LR
    tel["Android<br/>(côté Internet)"]
    fw["FW01"]
    subgraph dmz["DMZ · VLAN 60"]
        portail["PORTAIL01<br/>nginx"]
        nc["NEXTCLOUD01<br/>Nextcloud"]
    end
    dc["DC01<br/>annuaire"]
    fs["FS01<br/>fichiers"]

    tel -- "HTTPS" --> fw
    fw -- "F30 : 443" --> portail
    portail -- "F31 : HTTPS" --> nc
    nc -- "F32 : LDAPS" --> dc
    nc -- "F33 : SMB 3 chiffré" --> fs
```

- **Une seule entrée** : `FW01` ne redirige que le port 443, et seulement vers le portail.
- **Le portail ne voit rien d'autre** : hors agents Zabbix et Wazuh, il ne joint que Nextcloud, aucune machine interne.
- **Les droits restent ceux de `FS01`** : Nextcloud s'y connecte avec le compte de l'utilisateur, donc les ACL et l'audit s'appliquent.
- **Consulter, pas modifier** : Nextcloud monte les partages en lecture seule et ne stocke aucun fichier.
- **Pas de compte administrateur dans Nextcloud** : rien à deviner depuis Internet. L'administration se fait en SSH, avec `occ`.

---

## Déployer et vérifier

**Prérequis** : les étapes 1 à 6.

### Sur un labo déjà déployé : mettre à jour OVS et FW01

La DMZ ajoute deux cartes à `OVS` et un VLAN à `FW01`. cloud-init ne configure le réseau qu'au premier démarrage : `FW01` doit donc être recréé.

!!! warning "Coupure du labo"
    Tout le réseau du labo est coupé pendant ces commandes. Lire chaque plan OpenTofu avant de répondre `yes`.

```bash
# OVS : la VM redémarre avec ses deux nouvelles cartes, son disque est conservé
infra/bin/lab apply network -replace=module.ovs.libvirt_domain.vm
mise run ansible network

# FW01 : recréé depuis le code, avec le VLAN 60
infra/bin/lab apply firewall -replace=module.fw01.libvirt_volume.system
mise run forget-key fw01
mise run ansible firewall

# Annuaire, factures, supervision et détection
mise run ansible dc            # Groupes du partage FacturesClients
mise run ansible files         # Partage FacturesClients et factures fictives
mise run ansible supervision   # Réinstalle l'agent Zabbix de FW01, déclare la DMZ
mise run ansible siem          # Règles de détection de l'accès externe
```

### Créer la DMZ

```bash
mise run up nextcloud
mise run nextcloud:agents   # Agents Zabbix et Wazuh des deux machines
```

### Ouvrir Nextcloud « depuis Internet »

```bash
mise run nextcloud:web
```

Puis ouvrir [https://localhost:8445](https://localhost:8445) et accepter le certificat, signé par le labo.

Le tunnel sort sur l'hôte, **du côté extérieur de `FW01`** : la connexion passe ensuite par la règle F30 et le portail, comme celle d'un vrai visiteur. Le labo n'a toujours aucun port ouvert sur le vrai Internet.

!!! danger "Enregistrer le téléphone devant l'informatique"
    Le premier qui se connecte à un compte enregistre *son* téléphone. Le faire dès la remise du compte.

### Tester comme un visiteur

```bash
mise run nextcloud:test-proof
```

Le test passe par le WAN avec `hugo.lambert` (Commercial) et `sophie.morel` (RH) : compte RH refusé, mauvais mot de passe refusé, QR code, mot de passe seul refusé, mauvais code refusé, bon code accepté, facture ouverte et retrouvée dans l'audit de `FS01`, écriture et suppression refusées. Il dure environ une minute, car le portail ralentit les connexions. Les deux comptes doivent encore avoir leur mot de passe initial ; tout est remis en place à la fin.

### Démonstration sur Android

L'Android est un émulateur sur le Mac.

1. Installer [Android Studio](https://developer.android.com/studio) (`brew install --cask android-studio`), puis créer un appareil dans *Device Manager* avec une image **Google Play**.
2. Démarrer l'appareil et installer **Nextcloud** depuis le Play Store.
3. Laisser `mise run nextcloud:web` ouvert, puis lancer dans un autre terminal :

    ```bash
    mise run nextcloud:android
    ```

4. Dans l'application, saisir l'adresse `https://localhost:8445` et accepter le certificat.
5. Se connecter avec un compte du service Commercial, par exemple `camille.petit`, puis enregistrer le code TOTP dans une application d'authentification.

La commande `nextcloud:android` est à relancer après chaque redémarrage de l'émulateur. Elle fonctionne aussi avec un téléphone branché en USB (débogage USB activé).

!!! warning "Le compte doit déjà avoir changé son mot de passe initial"
    `DC01` refuse un compte qui n'a jamais ouvert de session. Se connecter une première fois sur `CLIENT01`, ou poser un mot de passe sur `DC01` : `sudo samba-tool user setpassword camille.petit`.

### Remettre à zéro le TOTP d'un utilisateur

```bash
mise run ssh nextcloud01
sudo runuser -u www-data -- php /var/www/nextcloud/occ twofactorauth:disable camille.petit totp
```

### Ce qui est vérifié automatiquement

`mise run verify nextcloud` contrôle :

- le portail : HTTPS seul, anciennes versions de TLS refusées, Nextcloud servi, aucune machine interne joignable ;
- Nextcloud : version, code conforme aux signatures de l'éditeur, services actifs ;
- l'annuaire en LDAPS avec vérification du certificat, et les seuls comptes du service Commercial ;
- le TOTP obligatoire et les trois partages proposés, tous en lecture seule ;
- les flux : `FS01` joignable en SMB, le reste du réseau interne fermé.

!!! warning "Ce qui n'est pas encore couvert"
    - **Pas de sauvegarde** de `NEXTCLOUD01`. Les fichiers restent sur `FS01`, sauvegardé. Une perte oblige seulement chacun à enregistrer de nouveau son téléphone.
    - **Lecture seule appliquée par Nextcloud**, pas par `FS01`, où les commerciaux gardent leurs droits du bureau.
    - **Phishing en temps réel** : un faux site qui relaie aussitôt mot de passe et code passe encore.
    - **Nextcloud ne se met pas à jour tout seul** : version et somme SHA-256 sont fixées dans le rôle, et le rôle n'effectue pas de montée de version.
    - **Mots de passe conservés** : l'application mobile n'envoie qu'un jeton, Nextcloud garde donc le mot de passe du domaine, chiffré, pour ouvrir les partages. Une prise de contrôle de `NEXTCLOUD01` exposerait les comptes qui s'y sont connectés.
    - **Verrouillage à distance** : 3 mauvais mots de passe bloquent le compte 15 minutes, y compris au bureau. Le seuil est de 5, mais Nextcloud présente chaque mot de passe deux fois à `DC01`. Le portail ralentit les essais, il ne supprime pas ce risque.

---

## Sous le capot (détails techniques)

??? info "Réseau et flux"
    | Flux | De | Vers | Service |
    |---|---|---|---|
    | **F30** | Internet | `PORTAIL01` | HTTPS 443, redirigé par `FW01` |
    | **F31** | `PORTAIL01` | `NEXTCLOUD01` | HTTPS 443, filtré par le pare-feu local (même VLAN) |
    | **F32** | `NEXTCLOUD01` | `DC01` | LDAPS 636 |
    | **F33** | `NEXTCLOUD01` | `FS01` | SMB 445 |
    | **F34** | DMZ | Internet | Mises à jour, HTTPS 443 |
    | **F35** | DMZ | `FW01` | DNS et heure |
    | **F36** | ADMIN | DMZ | SSH 22 |
    | **F37** | DMZ | `SIEM01` | Agents Wazuh 1514, 1515 |
    | **F28** | DMZ | `SUPERVISION01` | Agents Zabbix 10051 |

    Le VLAN 50 reste libre pour la zone NOMADES (VPN) envisagée dans la [mission 2](../rapport/mission-2.md#m2-limites).

??? info "Machines virtuelles — OpenTofu (`infra/11-nextcloud/tofu/`)"
    - **`portail01`** : 1 vCPU, 1 Gio de RAM, disque de 10 Gio, segment `seg-portail`.
    - **`nextcloud01`** : 2 vCPU, 4 Gio de RAM, disque de 30 Gio, segment `seg-nextcloud`.

??? info "Configuration — Ansible (`infra/11-nextcloud/ansible/`)"
    - **`portal`** : nginx, 10 essais de connexion par minute et par adresse, connexion à Nextcloud chiffrée et vérifiée. Pas de HSTS : par le tunnel, il s'appliquerait à tous les services `localhost` du visiteur.
    - **`nextcloud`** : Apache, PHP 8.4, PostgreSQL et Redis sur la même machine. Le code appartient à `root` : le serveur web ne peut pas le modifier. Les réglages sont dans `config/lab.config.php`.
    - **Journaux** : dans le journal système sous le nom `acces-externe`, avec un décodeur et les règles `100141` à `100143` sur `SIEM01`.
    - **`svc-nextcloud`** : compte de l'OU `Services`, sans droit particulier, qui lit l'annuaire. Refusé à l'ouverture de session sur `CLIENT01` (au prochain passage de l'étape 7).
    - **Données partagées** (`group_vars/all.yml`) : `nextcloud_services` (services autorisés) et `nextcloud_shares` (partages proposés). Les factures fictives viennent de `infra/6-files/ansible/roles/sample_invoices/`.
    - **Secrets générés** (hors Git, `infra/ansible/secrets/`) : `nextcloud-ldap-password`, `nextcloud-db-password`.
