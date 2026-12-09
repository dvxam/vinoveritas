// ==================================================================
// Annexes : extraits d'infrastructure en code et sorties de contrôles
// ==================================================================
#import "../macros.typ": *
#import "../tracabilite.typ": *

= Extraits de configuration (IaC) <annexe-iac>

L'ensemble du code OpenTofu, Ansible et Typst est versionné sur GitHub :
#link(depot-github)[`github.com/dvxam/vinoveritas`]. Les extraits
ci-dessous proviennent des étapes déployées dans #gh-dossier("infra"),
orchestrées depuis #gh-fichier("mise.toml").

#tableau(
  (auto, 1fr, 1fr),
  ([Étape], [Dépôt GitHub], [Contrôles `verify.yml`]),
  taille: petit,

  [1 — Hôte GCP],
  [#gh-dossier("infra/1-host")],
  [#gh-fichier("infra/1-host/ansible/roles/libvirt/tasks/verify.yml", texte: [`libvirt`]),
   #gh-fichier("infra/1-host/ansible/roles/images/tasks/verify.yml", texte: [`images`]),
   #gh-fichier("infra/1-host/ansible/roles/cockpit/tasks/verify.yml", texte: [`cockpit`])],

  [2 — Réseaux & OVS],
  [#gh-dossier("infra/2-network")],
  [#gh-fichier("infra/2-network/ansible/roles/networks/tasks/verify.yml", texte: [`networks`]),
   #gh-fichier("infra/2-network/ansible/roles/ovs/tasks/verify.yml", texte: [`ovs`])],

  [3 — pfSense],
  [#gh-dossier("infra/3-pfsense")],
  [#gh-fichier("infra/3-pfsense/ansible/roles/media/tasks/verify.yml", texte: [`media`]),
   #gh-fichier("infra/3-pfsense/ansible/roles/pfsense/tasks/verify.yml", texte: [`pfsense`])],

  [4 — ADMIN01],
  [#gh-dossier("infra/4-admin")],
  [#gh-fichier("infra/4-admin/ansible/roles/admin01/tasks/verify.yml", texte: [`admin01`])],
)

// ------------------------------------------------------------------
== Réseaux virtuels et Open vSwitch (étape 2) <annexe-reseau>
// ------------------------------------------------------------------
Déclaration des segments libvirt isolés
(#gh-fichier("infra/2-network/tofu/network.tf")) :

```hcl
resource "libvirt_network" "segment" {
  for_each  = local.ovs_ports       # seg-trunk, seg-admin, seg-dc…
  name      = each.key
  autostart = true
  bridge    = { name = each.key }   # pas d'adresse, pas de DHCP : un simple câble
}
```

Nommage persistant des cartes de la VM OVS par adresse MAC
(`/etc/systemd/network/10-<segment>.link`) :

```ini
[Match]
MACAddress=02:50:00:00:01:10

[Link]
Name=seg-admin
```

Table des cartes et VLAN
(#gh-fichier("infra/2-network/ansible/group_vars/all.yml")) et commandes
`ovs-vsctl` équivalentes appliquées par le rôle `ovs` :

```yaml
ovs_cards:
  - { link: seg-trunk,  mac: "02:50:00:00:01:01" }           # sans VLAN : trunk vers pfSense
  - { link: seg-admin,  mac: "02:50:00:00:01:10", vlan: 10 } # ADMIN01
  - { link: seg-dc,     mac: "02:50:00:00:01:20", vlan: 20 } # DC01
  - { link: seg-fs,     mac: "02:50:00:00:01:21", vlan: 20 } # FS01
  - { link: seg-siem,   mac: "02:50:00:00:01:22", vlan: 20 } # SIEM01
  - { link: seg-cli,    mac: "02:50:00:00:01:30", vlan: 30 } # CLIENT01
  - { link: seg-backup, mac: "02:50:00:00:01:40", vlan: 40 } # BACKUP01
```

```bash
ovs-vsctl add-br br0
ovs-vsctl add-port br0 seg-trunk                       # vers pfSense, toutes les VLAN
ovs-vsctl add-port br0 seg-admin tag=10                # ADMIN01
ovs-vsctl add-port br0 seg-dc tag=20                   # DC01
ovs-vsctl add-port br0 seg-fs tag=20                   # FS01
ovs-vsctl add-port br0 seg-siem tag=20                 # SIEM01
ovs-vsctl add-port br0 seg-cli tag=30                  # CLIENT01
ovs-vsctl add-port br0 seg-backup tag=40               # BACKUP01
ovs-vsctl add-port br0 mgmt tag=10 -- set interface mgmt type=internal
```


// ------------------------------------------------------------------
== Pare-feu pfSense (étape 3) <annexe-pfsense>
// ------------------------------------------------------------------
Zones et plan d'adressage partagé
(#gh-fichier("infra/3-pfsense/ansible/group_vars/all.yml") et
#gh-fichier("infra/3-pfsense/ansible/host_vars/pfsense.yml")) :

```yaml
# group_vars/all.yml
zones:
  admin: { vlan: 10, network: 10.50.10.0/24, gateway: 10.50.10.1 }
  serveurs: { vlan: 20, network: 10.50.20.0/24, gateway: 10.50.20.1 }
  ...

# host_vars/pfsense.yml
pfsense_zones:
  - { name: ADMIN, vlan: "{{ zones.admin.vlan }}",
      address: "{{ zones.admin.gateway }}" }
  - { name: SERVEURS, vlan: "{{ zones.serveurs.vlan }}",
      address: "{{ zones.serveurs.gateway }}" }
  ...
```

Extrait des règles de filtrage déclarées en données
(#gh-fichier("infra/3-pfsense/ansible/host_vars/pfsense.yml")) :

```yaml
pfsense_rules:
  - { name: F7 SMB FS01, interface: POSTES, protocol: tcp,
      source: NET:POSTES, destination: FS01, port: 445 }
  - { name: F21 WinRM POSTES (temporary), interface: ADMIN, protocol: tcp,
      source: NET:ADMIN, destination: NET:POSTES, port: 5986, disabled: true }
```


// ------------------------------------------------------------------
== Active Directory et postes (mission 4) <annexe-ad>
// ------------------------------------------------------------------
Promotion de DC01, liste des comptes utilisateurs et restriction du groupe
Administrateurs local sur CLIENT01 :

```yaml
- name: Create the forest and promote DC01
  microsoft.ad.domain:
    dns_domain_name: vinoveritas.local
    domain_netbios_name: VINOVERITAS
    safe_mode_password: "{{ windows_admin_password }}"
    install_dns: true
    reboot: true
```

```yaml
users:
  - { login: claire.martin, first: Claire, last: Martin,
      department: Comptabilite, title: Responsable comptable }
  - { login: thomas.bernard, first: Thomas, last: Bernard,
      department: Informatique, title: Responsable informatique, admin: true }
```

```yaml
- name: Only Administrator and Domain Admins in the local Administrators group
  ansible.windows.win_group_membership:
    name: Administrators
    members: [Administrator, VINOVERITAS\Domain Admins]
    state: pure
```


// ------------------------------------------------------------------
== Serveur de fichiers et groupes AGDLP (mission 5) <annexe-fichiers>
// ------------------------------------------------------------------
Création des groupes locaux de domaine et déclaration unique de la matrice
des partages :

```yaml
- name: One read-write group per share
  microsoft.ad.group:
    name: "DL_{{ item.name }}_RW"
    scope: domainlocal
    path: "OU=Groupes,DC=vinoveritas,DC=local"
    members:
      set: "{{ item.rw | map('regex_replace', '^', 'GG_') | list }}"
  loop: "{{ shares }}"
```

```yaml
shares:
  - { name: RH, data: "D1, dossiers du personnel, salaires", rw: [RH] }
  - { name: Comptabilite, data: "D2, factures, paie, RIB fournisseurs",
      rw: [Comptabilite], ro: [Direction] }
  - { name: Logistique, data: "D5, commandes, stocks, livraisons",
      rw: [Logistique], ro: [Commercial, Direction] }
```


= Sorties des contrôles automatisés <annexe-preuves>

Sorties brutes en lecture seule enregistrées par `mise run <étape>:proof`
dans #gh-dossier("report/preuves").

== Étape 1 — Hôte GCP

Playbook #gh-fichier("infra/1-host/ansible/host.yml") (`--tags verify`),
rôles #gh-fichier("infra/1-host/ansible/roles/libvirt/tasks/verify.yml", texte: [`libvirt`]),
#gh-fichier("infra/1-host/ansible/roles/images/tasks/verify.yml", texte: [`images`]) et
#gh-fichier("infra/1-host/ansible/roles/cockpit/tasks/verify.yml", texte: [`cockpit`]).

#preuve("host-verify.txt", [Contrôles de l'hôte : KVM, libvirt et Cockpit]) <preuve-hote>

== Étape 2 — Réseaux libvirt et Open vSwitch

Playbook #gh-fichier("infra/2-network/ansible/network.yml") (`--tags verify`),
rôles #gh-fichier("infra/2-network/ansible/roles/networks/tasks/verify.yml", texte: [`networks`]) et
#gh-fichier("infra/2-network/ansible/roles/ovs/tasks/verify.yml", texte: [`ovs`]).

#preuve("network-verify.txt", [Contrôles des réseaux libvirt et d'Open vSwitch]) <preuve-reseau>

== Étape 3 — pfSense

Playbook #gh-fichier("infra/3-pfsense/ansible/pfsense.yml") (`--tags verify`),
rôles #gh-fichier("infra/3-pfsense/ansible/roles/media/tasks/verify.yml", texte: [`media`]) et
#gh-fichier("infra/3-pfsense/ansible/roles/pfsense/tasks/verify.yml", texte: [`pfsense`]).

#preuve("pfsense-verify.txt", [Contrôles de pfSense : interfaces, services,
  règles, NAT sortant]) <preuve-pfsense>

== Étape 4 — ADMIN01

Playbook #gh-fichier("infra/4-admin/ansible/admin.yml") (`--tags verify`),
rôle #gh-fichier("infra/4-admin/ansible/roles/admin01/tasks/verify.yml", texte: [`admin01`]).

#preuve("admin-verify.txt", [Contrôles d'ADMIN01 : réseau, APT HTTPS, SSH,
  outils et flux F13/F14/T23]) <preuve-admin>

#todo[extraits de journaux et sorties des étapes suivantes (DC01, FS01, CLIENT01, SIEM01)]


= Référentiels complets (inventaires et matrices) <annexe-referentiels>

Tableaux exhaustifs retirés du corps des missions pour privilégier les
synthèses visuelles et la lisibilité.

// ------------------------------------------------------------------
== Inventaires des actifs, données et menaces (mission 1) <annexe-inventaires>
// ------------------------------------------------------------------
=== Actifs (`A1`–`A9`) <tab-actifs>
C : confidentialité, I : intégrité, D : disponibilité (échelle 1 à 4).

#tableau(
  (auto, 1fr, auto, auto, auto, auto, auto),
  ([ID], [Actif], [Type], [Service], [C], [I], [D]),
  centre: (0, 4, 5, 6),
  taille: petit,

  [A1], [Contrôleur de domaine (AD + DNS)],      [Serveur Windows],    [Informatique], [4], [4], [4],
  [A2], [Serveur de fichiers (remplace le NAS)], [Serveur Windows],    [Tous],         [4], [4], [4],
  [A3], [Postes de travail Windows 11],          [Poste de travail],   [Tous],         [2], [3], [2],
  [A4], [pfSense],                               [Pare-feu / routeur], [Informatique], [3], [4], [4],
  [A5], [Open vSwitch (VM Debian 13)],           [Commutateur réseau], [Informatique], [2], [4], [4],
  [A6], [Comptes à privilèges (admins du domaine, admins locaux)],
                                                 [Identité],           [Informatique], [4], [4], [3],
  [A7], [Comptes utilisateurs],                  [Identité],           [Tous],         [3], [3], [2],
  [A8], [Sauvegardes],                           [Données / stockage], [Informatique], [4], [4], [4],
  [A9], [Journaux de sécurité],                  [Données],            [Informatique], [3], [4], [2],
)

=== Données (`D1`–`D10`) <tab-donnees>

#tableau(
  (auto, 1fr, 1fr, 2.8cm, auto),
  ([ID], [Donnée], [Localisation], [Sensibilité], [Service]),
  centre: (0,),
  taille: petit,

  [D1],  [Dossiers du personnel, salaires, arrêts maladie],
         [Serveur de fichiers], [Très haute (RGPD, santé)], [RH],
  [D2],  [Factures, paie, RIB fournisseurs],
         [Serveur de fichiers], [Haute (intégrité critique)], [Comptabilité],
  [D3],  [Stratégie, contrats, marges],
         [Serveur de fichiers], [Haute], [Direction],
  [D4],  [Fichier clients, tarifs négociés],
         [Serveur de fichiers], [Haute (stratégique)], [Commercial],
  [D5],  [Commandes, stocks, planning des livraisons],
         [Serveur de fichiers], [Moyenne (disponibilité critique)], [Logistique],
  [D6],  [Base AD],
         [Contrôleur de domaine], [Critique], [Informatique],
  [D7],  [Documents communs],
         [Serveur de fichiers], [Moyenne], [Tous],
  [D8],  [Configurations (pfSense, GPO, scripts)],
         [pfSense, SYSVOL ; dépôt GitHub et copie sur ADMIN01],
         [Haute (reconstruction)], [Informatique],
  [D9],  [Journaux d'événements],
         [DC, FS01, postes, pfSense ; copie centralisée sur SIEM01],
         [Moyenne (intégrité critique)], [Informatique],
  [D10], [Sauvegarde],
         [Serveur de sauvegarde], [Critique (agrège tout)], [Informatique],
)

=== Menaces (`M1`–`M10`) <tab-menaces>

#tableau(
  (auto, 2.6cm, 2.2cm, 1fr),
  ([ID], [Menace], [Actifs visés], [Scénario]),
  centre: (0,),
  taille: petit,

  [M1],  [Ransomware], [A1, A2, A8],
         [Pièce jointe piégée ouverte sur un poste dont l'utilisateur est admin],
  [M2],  [Vol d'identifiants], [A6, A7],
         [Phishing, mot de passe faible ou compte partagé (Comptabilité)],
  [M3],  [Mouvements latéraux], [A1, A2, A3],
         [Rebond depuis un poste compromis avec droits admin partout],
  [M4],  [Exfiltration], [D1, D2, D3, D4, D10],
         [Copie du fichier clients/tarifs vers un concurrent ; fuite RH],
  [M5],  [Erreur humaine], [A1, A2, A4],
         [Suppression de fichiers, droits trop larges, clic sur un lien piégé],
  [M6],  [Indisponibilité], [A1, A2, A4, A5],
         [Panne DC, saturation disque, panne pfSense ou OVS],
  [M7],  [Fraude par ingénierie sociale], [D2, A7],
         [Faux courriel fournisseur de changement de RIB ou faux virement],
  [M8],  [Clés USB et supports amovibles], [A3, D4],
         [Clé USB infectée reçue d'un client],
  [M9],  [Sinistre physique], [A1, A2, A8],
         [Dégât des eaux ou coupure électrique touchant la salle serveurs],
  [M10], [Failles non corrigées], [A1, A2, A3, A4, A5],
         [Faille connue non corrigée sur Windows, Debian ou pfSense],
)

=== Échelles d'évaluation (`V` et `I`) <tab-echelles>

#tableau(
  (auto, auto, 1fr, auto, 1fr),
  ([Note], [Vraisemblance (V)], [Définition], [Impact (I)], [Définition]),
  centre: (0,),
  taille: petit,

  [1], [Rare], [Attaquant très compétent ou concours de circonstances],
  [Mineur], [Gêne ponctuelle < 1 h, sans perte de données],
  [2], [Possible], [Scénario connu demandant accès ou compétence],
  [Modéré], [Un service gêné < 1 jour ; perte limitée récupérable],
  [3], [Probable], [Scénario courant en PME, outils publics],
  [Grave], [Plusieurs services arrêtés > 1 jour ou fuite interne],
  [4], [Quasi certain], [Court terme sans action ou constat d'audit],
  [Critique], [Arrêt entreprise (nov.–déc.), perte définitive, CNIL, perte financière],
)


// ------------------------------------------------------------------
== Risques, plan de traitement et risques résiduels (mission 1) <annexe-risques>
// ------------------------------------------------------------------
=== Matrice des risques (`R1`–`R15`) <tab-matrice-risques>

#matrice-risques()

=== Plan de traitement priorisé (mesures 1 à 15) <tab-plan-traitement>

#plan-traitement()

=== Risques résiduels détaillés <tab-residuels>

#tableau(
  (2.2cm, 2.6cm, 1fr, 1fr),
  ([Statut], [Risque], [Pourquoi il reste], [Compensation ou piste]),
  taille: petit,
  marge: 4pt,

  [Accepté], [DC unique (R8)],
  [Un seul contrôleur de domaine faute de ressources],
  [Reconstruction par scripts et restauration testées ; 2#super[e] DC en production avant nov.–déc.],
  [Accepté], [pfSense et OVS uniques (R10)],
  [Point de défaillance unique],
  [Configuration exportée / IaC : remise en service rapide],
  [Accepté], [Clés USB (R13)],
  [Usage ponctuel],
  [Antivirus et absence de droits admin sur les postes],
  [Accepté], [Sinistre physique (R14)],
  [Interruption acceptée, pas la perte de données],
  [Copie hors site des sauvegardes et des scripts],
  [Réduit], [Ransomware (R1) / phishing (R3)],
  [Aucune mesure n'empêche à 100~% un clic utilisateur],
  [Défense en profondeur et réinstallation rapide par scripts],
  [Réduit], [Dépôt de scripts / Vault],
  [Dépendance au dépôt et au mot de passe du coffre],
  [Copies GitHub + ADMIN01, historique Git ; copie de secours hors ADMIN01],
  [Réduit], [MFA],
  [Non applicable à l'ouverture de session AD locale classique],
  [Limitée à l'administration ; politique mots de passe et comptes nominatifs],
  [Réduit], [Exfiltration HTTPS (R7)],
  [Trafic chiffré non inspecté par pfSense],
  [Alertes volumes sortants (SIEM01), clause de confidentialité],
  [Réduit], [Fraude au RIB (R12)],
  [Repose aussi sur une procédure humaine],
  [Droits restreints et traçabilité sur le fichier fournisseurs],
  [Hors périmètre], [Commerciaux itinérants],
  [VPN et sécurité des portables hors locaux],
  [Phase 2 ; aucune entrée WAN ouverte en attendant],
)


// ------------------------------------------------------------------
== Matrice détaillée des flux réseau (mission 2) <annexe-flux>
// ------------------------------------------------------------------
=== Flux autorisés (`F1`–`F26`) <tab-flux-ouverts>

#tableau(
  (auto, 2cm, 2.3cm, 3.6cm, 1fr, 1.6cm),
  ([\#], [Source], [Destination], [Service (port)], [Justification], [Risque lié]),
  taille: petit,
  marge: 4pt,

  [F1],  [POSTES],   [DC01],     [DNS (53 TCP/UDP)], [Résolution de noms, localisation du DC], [—],
  [F2],  [POSTES],   [DC01],     [Kerberos (88), kpasswd (464) TCP/UDP], [Authentification, changement de mot de passe], [R3],
  [F3],  [POSTES],   [DC01],     [LDAP (389 TCP/UDP), GC (3268 TCP)], [Lecture de l'annuaire], [—],
  [F4],  [POSTES],   [DC01],     [SMB (445 TCP)], [GPO et scripts (SYSVOL, NETLOGON)], [—],
  [F5],  [POSTES],   [DC01],     [RPC (135 + 49152–65535 TCP)], [Jonction au domaine, opérations AD], [R2],
  [F6],  [POSTES],   [DC01],     [NTP (123 UDP)], [Synchronisation horaire (Kerberos)], [—],
  [F7],  [POSTES],   [FS01],     [SMB (445 TCP)], [Accès aux partages], [R1, R4],
  [F8],  [POSTES],   [Internet], [HTTP/HTTPS (80, 443 TCP)], [Navigation, mises à jour Windows], [R7],
  [F9],  [DC01],     [pfSense],  [DNS (53), NTP (123)], [Redirection DNS et heure externe], [—],
  [F10], [SERVEURS], [Internet], [HTTPS (443 TCP)], [Mises à jour Windows/Debian et base Wazuh], [R7, R15],
  [F11], [ADMIN],    [SERVEURS], [RDP (3389), WinRM HTTPS (5986) TCP], [Administration distante depuis ADMIN01], [R5],
  [F12], [ADMIN],    [DC01],     [DNS (53 TCP/UDP)], [Résolution interne (ADMIN01 hors domaine)], [—],
  [F13], [ADMIN],    [pfSense],  [HTTPS (443), SSH (22)], [Administration du pare-feu], [—],
  [F14], [ADMIN],    [OVS],      [SSH (22)], [Administration du commutateur], [—],
  [F15], [BACKUP01], [FS01, DC01], [SMB (445 TCP)], [Sauvegarde en mode « pull » (fichiers + état système AD)], [R6],
  [F16], [POSTES],   [pfSense],  [DHCP (67/68 UDP)], [Attribution d'adresse aux postes], [—],
  [F17], [BACKUP01], [Internet], [HTTPS (443 TCP)], [Mises à jour Debian uniquement], [—],
  [F18], [ADMIN],    [Internet], [HTTPS (443 TCP)], [Mises à jour Debian/Wazuh (`SORTIE_ADMIN`) et GitHub], [—],
  [F19], [BACKUP01, OVS], [pfSense], [DNS (53 TCP/UDP)], [Résolution sans dépendre de l'AD], [R6],
  [F20], [pfSense],  [Internet], [HTTPS (443), DNS (53), NTP (123)], [Mises à jour pfSense, DNS et NTP], [R15],
  [F21], [ADMIN],    [POSTES],   [WinRM HTTPS (5986 TCP)], [*Temporaire* : configuration postes depuis ADMIN01], [R2, R5],
  [F22], [ADMIN01],  [BACKUP01], [SSH (22 TCP)], [*Temporaire* : configuration BACKUP01 (seule exception à X7)], [R6],
  [F23], [POSTES],   [SIEM01],   [Wazuh (1514, 1515 TCP)], [Envoi journaux des postes], [R7, R12],
  [F24], [BACKUP01], [SIEM01],   [Wazuh (1514, 1515 TCP)], [Envoi journaux BACKUP01 (initié par BACKUP01)], [R6],
  [F25], [ADMIN],    [SIEM01],   [HTTPS (443), SSH (22), Wazuh (1514, 1515)], [Console Wazuh, admin SIEM01, agents ADMIN/OVS], [R5, R7, R12],
  [F26], [pfSense],  [SIEM01],   [Syslog (514 UDP)], [Envoi journaux pare-feu], [R7],
)

=== Flux explicitement refusés (`X1`–`X8`) <tab-flux-refuses>

#tableau(
  (auto, auto, auto, auto, 1fr),
  ([\#], [Source], [Destination], [Service], [Pourquoi c'est interdit]),
  taille: petit,

  [X1], [WAN],        [Toute zone interne], [Tout], [Aucune machine interne exposée (sujet)],
  [X2], [WAN],        [pfSense],            [HTTPS, SSH], [Administration uniquement depuis ADMIN],
  [X3], [POSTES],     [SERVEURS],           [RDP, WinRM], [Empêche administration et rebond depuis un poste (R2)],
  [X4], [POSTES],     [ADMIN],              [Tout], [Zone faible confiance isolée de ADMIN],
  [X5], [POSTES],     [Internet],           [DNS (53)], [DNS forcé via DC01 (anti-exfiltration)],
  [X6], [SERVEURS],   [Internet],           [Tout sauf 443], [Un serveur ne navigue pas (R7)],
  [X7], [Toute zone], [SAUVEGARDE],         [Tout], [Seul BACKUP01 initie les connexions (R6 ; exception temporaire F22)],
  [X8], [SERVEURS],   [POSTES],             [Tout], [Un serveur n'initie pas de connexion vers un poste],
)


// ------------------------------------------------------------------
== Détail des tests de flux réseau (mission 3) <annexe-tests-m3>
// ------------------------------------------------------------------
#tests-flux(3)


// ------------------------------------------------------------------
== Annuaire des comptes nominatifs (mission 4) <annexe-comptes>
// ------------------------------------------------------------------
#tableau(
  (auto, auto, auto, 1fr),
  ([Identifiant], [Nom], [Service], [Fonction]),
  taille: petit,

  [`helene.garnier`],  [Hélène Garnier],  [Direction],    [Directrice générale],
  [`paul.lefevre`],    [Paul Lefèvre],    [Direction],    [Directeur administratif et financier],
  [`sophie.morel`],    [Sophie Morel],    [RH],           [Responsable RH],
  [`julien.fabre`],    [Julien Fabre],    [RH],           [Gestionnaire paie],
  [`claire.martin`],   [Claire Martin],   [Comptabilité], [Responsable comptable],
  [`nicolas.roux`],    [Nicolas Roux],    [Comptabilité], [Comptable fournisseurs],
  [`emilie.faure`],    [Émilie Faure],    [Comptabilité], [Comptable clients],
  [`thomas.bernard`],  [Thomas Bernard],  [Informatique], [Responsable informatique],
  [`lea.girard`],      [Léa Girard],      [Informatique], [Technicienne systèmes et réseaux],
  [`antoine.durand`],  [Antoine Durand],  [Commercial],   [Directeur commercial],
  [`camille.petit`],   [Camille Petit],   [Commercial],   [Commerciale grands comptes],
  [`hugo.lambert`],    [Hugo Lambert],    [Commercial],   [Commercial export],
  [`marc.blanc`],      [Marc Blanc],      [Logistique],   [Responsable logistique],
  [`ines.robin`],      [Inès Robin],      [Logistique],   [Préparatrice de commandes],
  [`lucas.chevalier`], [Lucas Chevalier], [Logistique],   [Chef de chai],
)
