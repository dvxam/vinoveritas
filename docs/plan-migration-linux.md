# Migration : pfSense et Windows remplacés par Linux

!!! info "Statut"
    **Réalisée dans le code, à déployer et prouver sur le labo.** Le code des étapes 3 à 7 et le rapport ont été réécrits en une seule pull request ; aucune de ces étapes n'a encore été appliquée sur le labo, et les preuves (`report/preuves/*-verify.txt`) restent à produire.

## Décisions

| Machine | Avant (sujet) | Après |
|---|---|---|
| Pare-feu / routeur | pfSense | **FW01**, Debian 13 : nftables, Kea (DHCP), Unbound (DNS), chrony (NTP), rsyslog |
| Contrôleur de domaine | DC01, Windows Server 2022 | **DC01**, Debian 13 : Samba AD DC (`vinoveritas.local`) |
| Serveur de fichiers | FS01, Windows Server 2022 | **FS01**, Debian 13 : Samba membre du domaine |
| Poste client | CLIENT01, Windows 11 | **CLIENT01**, Ubuntu Desktop 26.04 LTS : realmd + SSSD |

Inchangés : OVS, ADMIN01, BACKUP01, SIEM01 (Debian 13), adressage, VLAN, identifiants A/D/M/R/F/X/T.

**Écart au sujet, assumé** : le sujet impose Windows (et parle de pfSense). Le rapport le dit dans le contexte et en mission 2 ; la justification reste à rédiger par l'auteur.

## Correspondance des mesures

| Mesure Windows d'origine | Équivalent Linux | Écart documenté |
|---|---|---|
| Interface web pfSense (F13 : 443 + 22) | SSH seul depuis ADMIN | F13 réduit au port 22 ; captures pfSense remplacées par les sorties de contrôle |
| Alias FQDN `SORTIE_ADMIN` | Ensemble nftables rafraîchi périodiquement sur FW01 | nftables ne résout pas les noms lui-même |
| Règles temporaires F21, F22 désactivées | Chargées seulement avec `firewall_enable` (`firewall:open-f21`, `firewall:close`) | — |
| Comptes d'admin séparés, Protected Users | Comptes `adm-*`, refusés à l'ouverture de session sur les postes | Pas de Protected Users ni de silos (niveau fonctionnel de Samba) |
| LAPS | Aucun compte du domaine dans `sudo` sur le poste | Pas de mot de passe local géré : compensation à expliquer |
| GPO | Ansible (et ADSys sur Ubuntu, à étudier) | Certaines règles ADSys demandent Ubuntu Pro : à vérifier |
| Pare-feu Windows | Pare-feu local (nftables) sur chaque machine | — |
| NTFS + partages, AGDLP | ACL POSIX et accès aux partages par groupes `DL_`, mêmes groupes AGDLP | — |
| SMB 3 chiffré | Chiffrement imposé par Samba | — |
| Audit d'accès aux fichiers | `full_audit` de Samba, journal système, SIEM01 | — |
| BitLocker | LUKS | Déverrouillage au démarrage d'une VM : à décider |
| Mises à jour Windows | `unattended-upgrades` | — |
| Accès admin RDP + WinRM (F11) | SSH (22) | Matrice de flux revue |

Flux AD (F1 à F6) : pour des clients Linux, la plage RPC (135, 49152–65535) n'est plus ouverte ; restent 53, 88, 464, 389, 3268, 445 et 123. Seul FS01, membre du domaine par winbind, garde le RPC vers DC01 (F27, interne au VLAN 20).

## Ce qui a été fait

| Étape | Contenu | Documentation |
|---|---|---|
| Cadrage | `AGENTS.md`, contexte, mission 2, données YAML (identifiants inchangés) | — |
| 3 | `infra/3-firewall` remplace `infra/3-pfsense` (supprimé) | [Étape 3](labo/etape-3-firewall.md) |
| 4 | ADMIN01 adapté à FW01 et à l'administration par SSH | [Étape 4](labo/etape-4-admin.md) |
| 5 | `infra/5-dc` : DC01 Samba AD | [Étape 5](labo/etape-5-dc.md) |
| 6 | `infra/6-files` : FS01 Samba | [Étape 6](labo/etape-6-files.md) |
| 7 | `infra/7-client` : CLIENT01 Ubuntu Desktop | [Étape 7](labo/etape-7-client.md) |
| Partagé | Module `debian_vm` (nom de carte, `wait`, `vlans`), image Ubuntu à l'étape 1, inventaire et variables dans `infra/ansible/`, rôle `debian_base` | [Architecture](architecture.md) |

## Reste à faire sur le labo

1. Détruire la VM pfSense avec l'ancien code (état OpenTofu sous le préfixe `infra/3-pfsense/tofu` du bucket), puis supprimer ce préfixe.
2. `mise run firewall:up`, `admin:up`, `dc:up`, `files:up`, `client:up`, dans cet ordre.
3. Committer les `.terraform.lock.hcl` des nouvelles étapes et les preuves de `report/preuves/`.
4. Mettre à jour le statut des tests dans `report/data/tests.yaml`, puis `mise run report:check`.

## Points à trancher par l'auteur

1. Justification de l'écart au sujet, et accord éventuel de l'enseignant.
2. Ubuntu Pro (gratuit à titre personnel) pour les règles ADSys qui l'exigent, ou non.
3. LUKS sur des VM : clé au démarrage (console), TPM virtuel, ou mesure non réalisée + compensation.
4. Type de version pour la PR (`feat!` ou `feat`).
