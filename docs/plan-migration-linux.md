# Plan de migration : pfSense et Windows remplacés par Linux

> Document de travail, à valider avant toute modification. Une étape = une pull request.

## Décisions

| Machine | Avant | Après |
|---|---|---|
| Pare-feu / routeur | pfSense | **FW01**, Debian 13 : nftables, Kea (DHCP), Unbound (DNS), rsyslog |
| Contrôleur de domaine | DC01, Windows Server 2022 | **DC01**, Debian 13 : Samba AD DC (`vinoveritas.local`) |
| Serveur de fichiers | FS01, Windows Server 2022 | **FS01**, Debian 13 : Samba membre du domaine |
| Poste client | CLIENT01, Windows 11 | **CLIENT01**, Ubuntu Desktop 26.04 LTS : SSSD + ADSys |

Inchangés : OVS, ADMIN01, BACKUP01, SIEM01 (Debian 13), adressage, VLAN, identifiants A/D/M/R/F/X/T.

**Écart au sujet, assumé** : le sujet impose Windows (et parle de pfSense). Le rapport doit le dire
clairement, dans le contexte et en mission 2, avec la justification retenue (à rédiger par l'auteur :
ne pas l'inventer).

## Ce qui change dans les mesures

| Mesure Windows actuelle | Équivalent Linux | Écart à documenter |
|---|---|---|
| Interface web pfSense (F13 : 443 + 22) | SSH seul depuis ADMIN | F13 réduit au port 22 ; captures pfSense remplacées par `nft list ruleset` |
| Alias FQDN `SORTIE_ADMIN` | Set nftables alimenté par Unbound ou un timer de résolution | nftables ne résout pas les noms lui-même |
| Règles temporaires F21, F22 désactivées | Chaîne séparée, activée par variable Ansible | — |
| Comptes d'admin séparés, Protected Users | Comptes `adm-*`, sudo par groupe AD, SSH restreint | Pas de Protected Users ni de silos (niveau fonctionnel Samba 2008 R2) |
| LAPS | `root` verrouillé, élévation par groupe AD | Pas de mot de passe local géré : compensation à expliquer |
| GPO | ADSys sur CLIENT01 (dconf, sudo, scripts) ; Ansible ailleurs | Certaines règles ADSys demandent Ubuntu Pro : **à vérifier** |
| Pare-feu Windows (T21, mesure « pare-feu Windows actif ») | nftables local sur chaque machine | — |
| NTFS + partages, AGDLP | ACL Samba (`vfs_acl_xattr`), mêmes groupes AGDLP | — |
| SMB 3 chiffré | `smb encrypt = required` | — |
| Audit d'accès aux fichiers | `vfs_full_audit` → rsyslog → Wazuh | — |
| BitLocker | LUKS | Déverrouillage au démarrage d'une VM : à décider |
| Mises à jour Windows | `unattended-upgrades` | — |
| Journaux d'événements Windows | journald / auditd → agent Wazuh | — |
| Accès admin RDP + WinRM (F11, port 3389/5986) | SSH (22) | Matrice de flux à revoir |

Flux AD (F1 à F6) : pour des clients Linux, retirer 135 et 49152-65535 si les tests le confirment ;
garder 53, 88, 464, 389, 636, 3268, 445, 123.

## Étapes

### 0. Cadrage (docs + rapport, sans labo)

- `AGENTS.md` : machines, « Debian partout sauf CLIENT01 (Ubuntu) », plus de Windows imposé.
- `report/sections/contexte.typ`, `mission2.typ` : écart au sujet, schéma, tableau des machines,
  matrice de flux (F11, F13, F1–F6), hypothèses (« cinq machines imposées »).
- `report/data/*.yaml` : mesures 1, 6, 10…, risques (« Panne de pfSense », « faille Windows »),
  tests T9, T10, T14, T19, T20, T21, T23 réécrits sans changer leurs identifiants.

### 1. `infra/3-firewall` (remplace `infra/3-pfsense`)

- OpenTofu : VM FW01 via `modules/debian_vm`, une carte `nat` (WAN), une carte trunk.
- Ansible, rôle `firewall` : VLAN sur le trunk (systemd-networkd), nftables (sets = anciens alias,
  une chaîne par zone d'entrée, politique `drop` journalisée), Kea sur POSTES, Unbound,
  rsyslog vers SIEM01 ; `tasks/verify.yml` reprenant les contrôles de `pfsense/tasks/verify.yml`.
- `group_vars/all.yml` : `ips.pfsense` → `ips.fw01`, suppression de `pfsense_*`.
- `mise.toml` : tâches `firewall:*` à la place de `pfsense:*`, `lab:up` / `lab:proof`.
- Bascule : détruire la VM pfSense (`pfsense:` OpenTofu destroy, préfixe d'état GCS), puis
  supprimer `infra/3-pfsense`, `docs/labo/etape-3-pfsense.md`, `report/preuves/pfsense-verify.txt`.
- Rapport : mission 3 réécrite (43 mentions), captures m3-04a à m3-15 retirées, preuve
  `firewall-verify.txt`.

### 2. `infra/4-admin` : ajustements

- `verify.yml` et `verify_from_admin.yml` : FW01 au lieu de pfSense, SSH au lieu de WinRM/RDP.
- Inventaire : entrée `dc01` en WinRM supprimée.

### 3. `infra/5-dc` : DC01 Samba AD

- `samba-tool domain provision`, DNS interne Samba, NTP (chrony + `ntp_signd`).
- OU, comptes, groupes et comptes `adm-*` déclarés en variables, créés par `samba-tool`.
- Mission 4 réécrite (installation, OU, comptes, « GPO » → politiques).

### 4. `infra/6-files` : FS01 Samba membre

- Jonction au domaine (`net ads join`), partages, ACL, chiffrement, audit.
- Mission 5 réécrite (NTFS → ACL Samba, BitLocker → LUKS).

### 5. `infra/7-client` : CLIENT01 Ubuntu Desktop

- Image cloud Ubuntu + `ubuntu-desktop-minimal` (ou autoinstall), jonction `realm join`, ADSys,
  montage des partages par Kerberos, USBGuard, AppArmor, LUKS.
- Mission 6 rédigée directement pour Linux.

### 6. Suite inchangée

SIEM01 (mission 7, sources Linux uniquement), BACKUP01, mission 8 et synthèse mises à jour.

## Points à trancher par l'auteur

1. Justification de l'écart au sujet, et accord éventuel de l'enseignant.
2. Ubuntu Pro (gratuit à titre personnel) pour les règles ADSys qui l'exigent, ou non.
3. LUKS sur des VM : clé au démarrage (console), TPM virtuel, ou mesure non réalisée + compensation.
4. Type de version pour la PR de l'étape 1 (`feat(firewall)!` ou `feat(firewall)`).
