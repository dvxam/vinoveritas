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
   #gh-fichier("infra/ansible/roles/cockpit/tasks/verify.yml", texte: [`cockpit`])],

  [2 — Réseaux & OVS],
  [#gh-dossier("infra/2-network")],
  [#gh-fichier("infra/2-network/ansible/roles/networks/tasks/verify.yml", texte: [`networks`]),
   #gh-fichier("infra/2-network/ansible/roles/ovs/tasks/verify.yml", texte: [`ovs`])],

  [3 — FW01],
  [#gh-dossier("infra/3-firewall")],
  [#gh-fichier("infra/3-firewall/ansible/roles/firewall/tasks/verify.yml", texte: [`firewall`])],

  [4 — ADMIN01],
  [#gh-dossier("infra/4-admin")],
  [#gh-fichier("infra/4-admin/ansible/roles/admin01/tasks/verify.yml", texte: [`admin01`])],

  [5 — DC01],
  [#gh-dossier("infra/5-dc")],
  [#gh-fichier("infra/ansible/roles/debian_base/tasks/verify.yml", texte: [`debian_base`]),
   #gh-fichier("infra/ansible/roles/samba_dc/tasks/verify.yml", texte: [`samba_dc`]),
   #gh-fichier("infra/ansible/roles/ad_directory/tasks/verify.yml", texte: [`ad_directory`])],

  [6 — FS01],
  [#gh-dossier("infra/6-files")],
  [#gh-fichier("infra/ansible/roles/file_server/tasks/verify.yml", texte: [`file_server`]),
   #gh-fichier("infra/6-files/ansible/roles/share_rights/tasks/verify.yml", texte: [`share_rights`])],

  [7 — CLIENT01],
  [#gh-dossier("infra/7-client")],
  [#gh-fichier("infra/7-client/ansible/roles/client/tasks/verify.yml", texte: [`client`])],

  [8 — SUPERVISION01],
  [#gh-dossier("infra/8-supervision")],
  [#gh-fichier("infra/8-supervision/ansible/roles/zabbix_server/tasks/verify.yml", texte: [`zabbix_server`]),
   #gh-fichier("infra/8-supervision/ansible/roles/zabbix_agent/tasks/verify.yml", texte: [`zabbix_agent`])],

  [9 — SIEM01],
  [#gh-dossier("infra/9-siem")],
  [#gh-fichier("infra/9-siem/ansible/roles/wazuh_server/tasks/verify.yml", texte: [`wazuh_server`]),
   #gh-fichier("infra/9-siem/ansible/roles/wazuh_agent/tasks/verify.yml", texte: [`wazuh_agent`])],

  [Recette transverse],
  [#gh-dossier("infra/tests")],
  [#gh-fichier("infra/tests/recette.yml", texte: [`recette.yml`])],
)

Les rôles communs à plusieurs étapes (`debian_base`, `samba_dc`,
`ad_directory`…) sont rangés dans #gh-dossier("infra/ansible/roles"), avec
l'inventaire et les variables partagées (#gh-fichier("infra/ansible/group_vars/all.yml")).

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
(#gh-fichier("infra/2-network/ansible/host_vars/ovs.yml")) et commandes
`ovs-vsctl` équivalentes appliquées par le rôle `ovs` :

```yaml
ovs_cards:
  - { link: seg-trunk,  mac: "02:50:00:00:01:01" }           # sans VLAN : trunk vers FW01
  - { link: seg-admin,  mac: "02:50:00:00:01:10", vlan: 10 } # ADMIN01
  - { link: seg-dc,     mac: "02:50:00:00:01:20", vlan: 20 } # DC01
  - { link: seg-fs,     mac: "02:50:00:00:01:21", vlan: 20 } # FS01
  - { link: seg-siem,   mac: "02:50:00:00:01:22", vlan: 20 } # SIEM01
  - { link: seg-supervision, mac: "02:50:00:00:01:23", vlan: 20 } # SUPERVISION01
  - { link: seg-cli,    mac: "02:50:00:00:01:30", vlan: 30 } # CLIENT01
  - { link: seg-backup, mac: "02:50:00:00:01:40", vlan: 40 } # BACKUP01
```

```bash
ovs-vsctl add-br br0
ovs-vsctl add-port br0 seg-trunk                       # vers FW01, toutes les VLAN
ovs-vsctl add-port br0 seg-admin tag=10                # ADMIN01
ovs-vsctl add-port br0 seg-dc tag=20                   # DC01
ovs-vsctl add-port br0 seg-fs tag=20                   # FS01
ovs-vsctl add-port br0 seg-siem tag=20                 # SIEM01
ovs-vsctl add-port br0 seg-supervision tag=20          # SUPERVISION01
ovs-vsctl add-port br0 seg-cli tag=30                  # CLIENT01
ovs-vsctl add-port br0 seg-backup tag=40               # BACKUP01
ovs-vsctl add-port br0 mgmt tag=10 -- set interface mgmt type=internal
```


// ------------------------------------------------------------------
== Pare-feu FW01 (étape 3) <annexe-fw01>
// ------------------------------------------------------------------
Cartes et interfaces VLAN posées par cloud-init
(#gh-fichier("infra/3-firewall/tofu/fw01.tf"), extrait simplifié) :

```hcl
cards = [
  { network = "nat", mac = "02:50:00:00:00:00", dhcp = true, name = "wan" },
  { network = "seg-trunk", mac = "02:50:00:00:00:01", name = "trunk" },
]
vlans = {
  admin      = { id = 10, card = 1, ip = "10.50.10.1/24" }
  serveurs   = { id = 20, card = 1, ip = "10.50.20.1/24" }
  postes     = { id = 30, card = 1, ip = "10.50.30.1/24" }
  sauvegarde = { id = 40, card = 1, ip = "10.50.40.1/24" }
}
```

Règles de filtrage déclarées en données, en syntaxe nftables
(#gh-fichier("infra/3-firewall/ansible/host_vars/fw01.yml")) :

```yaml
firewall_forward_rules:
  - { name: F7 SMB FS01,
      match: 'iifname "postes" ip daddr $FS01 tcp dport 445' }
  - { name: F11 SSH SERVEURS,
      match: 'iifname "admin" ip saddr $NET_ADMIN ip daddr $NET_SERVEURS tcp dport 22' }
  - { id: F21, temporary: true, name: F21 SSH POSTES (temporary),
      match: 'iifname "admin" ip saddr $NET_ADMIN ip daddr $NET_POSTES tcp dport 22' }
```

Squelette du jeu de règles généré
(#gh-fichier("infra/3-firewall/ansible/roles/firewall/templates/nftables.conf.j2")) :

```
table inet filter {
  set sortie_admin { type ipv4_addr; flags timeout; }  # rempli par fw01-sortie-admin (F18)
  chain forward {
    type filter hook forward priority filter; policy drop;
    ct state established,related accept
    iifname "postes" ip daddr $FS01 tcp dport 445 accept comment "F7 SMB FS01"
    ...
    log prefix "fw01 drop forward: " level info
  }
}
table ip nat {
  chain postrouting {
    type nat hook postrouting priority srcnat; policy accept;
    oifname "wan" masquerade
  }
}
```


// ------------------------------------------------------------------
== Active Directory et postes (mission 4) <annexe-ad>
// ------------------------------------------------------------------
Création du domaine sur DC01
(#gh-fichier("infra/ansible/roles/samba_dc/tasks/main.yml")) et liste des
comptes (#gh-fichier("infra/ansible/group_vars/all.yml")) :

```yaml
- name: Create the domain (once)
  ansible.builtin.command:
    argv:
      - samba-tool
      - domain
      - provision
      - --realm={{ lab_realm }}
      - --domain={{ lab_netbios }}
      - --server-role=dc
      - --dns-backend=SAMBA_INTERNAL
      - --adminpass={{ samba_dc_admin_password }}
      - --option=dns forwarder = {{ samba_dc_dns_forwarder }}
    creates: /var/lib/samba/private/sam.ldb
```

```yaml
ad_users:
  - { login: claire.martin, first: Claire, last: Martin,
      service: Comptabilite, title: Responsable comptable }
  - { login: thomas.bernard, first: Thomas, last: Bernard,
      service: Informatique, title: Responsable informatique, admin: true }
```

Accès refusé aux administrateurs du domaine sur CLIENT01 (modèle SSSD
#gh-fichier("infra/7-client/ansible/roles/client/templates/sssd.conf.j2"),
extrait) :

```ini
[domain/{{ lab_domain }}]
id_provider = ad
use_fully_qualified_names = False
fallback_homedir = /home/%u
# Every domain account may log on, except the members of these groups
access_provider = simple
simple_deny_groups = {{ client_deny_groups | join(', ') }}
```


// ------------------------------------------------------------------
== Serveur de fichiers et groupes AGDLP (mission 5) <annexe-fichiers>
// ------------------------------------------------------------------
Déclaration unique de la matrice des partages
(#gh-fichier("infra/ansible/group_vars/all.yml")), lue par le rôle
`ad_directory` (groupes `DL_` sur DC01) et par le rôle `file_server`
(partages et ACL sur FS01) :

```yaml
shares:
  - { name: RH, data: "D1, dossiers du personnel, salaires", rw: [RH] }
  - { name: Comptabilite, data: "D2, factures, paie, RIB fournisseurs",
      rw: [Comptabilite], ro: [Direction] }
  - { name: Logistique, data: "D5, commandes, stocks, livraisons",
      rw: [Logistique], ro: [Commercial, Direction] }
```

Modèle de `smb.conf` sur FS01
(#gh-fichier("infra/ansible/roles/file_server/templates/smb.conf.j2"), extrait) :

```ini
[global]
	server min protocol = SMB3
	server smb encrypt = required
	restrict anonymous = 2
	map to guest = never
	vfs objects = acl_xattr
{% for share in shares %}

[{{ share.name }}]
	path = {{ file_server_root }}/{{ share.name }}
	access based share enum = yes
	valid users = {{ file_server_groups[share.name] | ... }}
	write list = @"domain admins" @"dl_{{ share.name | lower }}_rw"
{% if share.ro is defined %}
	read list = @"dl_{{ share.name | lower }}_ro"
{% endif %}
{% endfor %}
```


= Sorties des contrôles automatisés <annexe-preuves>

Sorties brutes en lecture seule enregistrées par `mise run proof <étape>`
dans #gh-dossier("report/preuves").

== Étape 1 — Hôte GCP

Playbook #gh-fichier("infra/1-host/ansible/host.yml") (`--tags verify`),
rôles #gh-fichier("infra/1-host/ansible/roles/libvirt/tasks/verify.yml", texte: [`libvirt`]),
#gh-fichier("infra/1-host/ansible/roles/images/tasks/verify.yml", texte: [`images`]) et
#gh-fichier("infra/ansible/roles/cockpit/tasks/verify.yml", texte: [`cockpit`]).

#preuve("host-verify.txt", [Contrôles de l'hôte : KVM, libvirt et Cockpit]) <preuve-hote>

== Étape 2 — Réseaux libvirt et Open vSwitch

Playbook #gh-fichier("infra/2-network/ansible/network.yml") (`--tags verify`),
rôles #gh-fichier("infra/2-network/ansible/roles/networks/tasks/verify.yml", texte: [`networks`]) et
#gh-fichier("infra/2-network/ansible/roles/ovs/tasks/verify.yml", texte: [`ovs`]).

#preuve("network-verify.txt", [Contrôles des réseaux libvirt et d'Open vSwitch]) <preuve-reseau>

== Étape 3 — FW01

Playbook #gh-fichier("infra/3-firewall/ansible/firewall.yml") (`--tags verify`),
rôle #gh-fichier("infra/3-firewall/ansible/roles/firewall/tasks/verify.yml", texte: [`firewall`]).

#preuve("firewall-verify.txt", [Contrôles de FW01 : interfaces, routage,
  services, règles, NAT sortant, journaux]) <preuve-fw01>

== Étape 4 — ADMIN01

Playbook #gh-fichier("infra/4-admin/ansible/admin.yml") (`--tags verify`),
rôle #gh-fichier("infra/4-admin/ansible/roles/admin01/tasks/verify.yml", texte: [`admin01`]).

#preuve("admin-verify.txt", [Contrôles d'ADMIN01 : réseau, APT HTTPS, SSH,
  outils et flux F13/F14/T23]) <preuve-admin>

== Étape 5 — DC01

Playbook #gh-fichier("infra/5-dc/ansible/dc.yml") (`--tags verify`), rôles
`debian_base`, `samba_dc`, `ad_directory` et `samba_backup`.

#preuve("dc-verify.txt", [Contrôles de DC01 : domaine, DNS, heure, OU,
  comptes, groupes et sauvegarde]) <preuve-dc>

Test de restauration (`mise run dc:backup-proof`) : nouvelle sauvegarde, puis
restauration dans un dossier isolé
(#gh-fichier("infra/5-dc/ansible/roles/samba_backup/tasks/restore_test.yml")).

#preuve("dc-backup-verify.txt", [Sauvegarde de Samba AD et restauration
  isolée]) <preuve-dc-sauvegarde>

== Étape 6 — FS01

Playbook #gh-fichier("infra/6-files/ansible/files.yml") (`--tags verify`),
rôles `debian_base`, `data_encryption`, `file_server`, `cockpit` et
`share_rights`.

#preuve("files-verify.txt", [Contrôles de FS01 : volume chiffré, jonction,
  partages, ACL, chiffrement SMB]) <preuve-fs>

== Étape 7 — CLIENT01

Playbook #gh-fichier("infra/7-client/ansible/client.yml") (`--tags verify`,
règle F21 ouverte), rôle `client`.

#preuve("client-verify.txt", [Contrôles de CLIENT01 : domaine, DHCP,
  administrateurs, pare-feu]) <preuve-client>

== Étape 8 — SUPERVISION01

Playbook #gh-fichier("infra/8-supervision/ansible/supervision.yml")
(`--tags verify`), rôles `debian_base`, `zabbix_server` et `zabbix_agent`.

#preuve("supervision-verify.txt", [Contrôles de SUPERVISION01 et des agents
  Zabbix : services, console HTTPS, chiffrement PSK et remontée des
  mesures]) <preuve-supervision>

== Étape 10 — BACKUP01

Playbook #gh-fichier("infra/10-backup/ansible/backup.yml") (`--tags verify`,
règle F22 ouverte), rôles `debian_base`, `restic_backup` et `backrest`, puis test de
restauration (`mise run backup:restore-proof`).

#preuve("backup-verify.txt", [Contrôles de BACKUP01 : flux, planification,
  sauvegardes récentes, intégrité et chiffrement du dépôt]) <preuve-backup>

#preuve("backup-restore-verify.txt", [Perte d'un fichier de FS01 et
  restauration depuis BACKUP01]) <preuve-backup-restauration>

== Étape 11 — PORTAIL01 et NEXTCLOUD01

Playbook #gh-fichier("infra/11-nextcloud/ansible/nextcloud.yml") (`--tags
verify`), rôles `debian_base`, `dmz_clock`, `nextcloud` et `portal`, puis
parcours d'un visiteur depuis le WAN (`mise run nextcloud:test-proof`).

#preuve("nextcloud-visitor-verify.txt", [Parcours d'un visiteur depuis le WAN :
  refus, second facteur, facture lue, écriture refusée, audit de FS01])

#todo[preuve `nextcloud-verify.txt`]

== Étape 12 — IA01

Playbook #gh-fichier("infra/12-ia/ansible/ia.yml") (`--tags verify`), rôles
`debian_base`, `data_encryption`, `ollama`, `open_webui` et `file_index`, puis questions de test
(`mise run ia:test-proof`).

#preuve("ia-verify.txt", [Contrôles d'IA01 : volume chiffré, modèles, comptes,
  absence d'accès à Internet, droits de chaque base]) <preuve-ia>

#preuve("ia-questions-verify.txt", [Questions à l'assistant : bases consultées
  par chaque service, puis salaire demandé par RH et par Commercial])

== Recette transverse (flux, annuaire et partages)

Playbook #gh-fichier("infra/tests/recette.yml") exécuté par
`mise run lab:test-proof` en trois phases (`pre-f21`, ouverture temporaire de
F21 puis `with-f21`, fermeture de F21 puis `post-f21`).

#preuve("recette-verify.txt", [Tests de recette transverses : flux réseau
  M3, annuaire M4, partages SMB~3 et audit M5]) <preuve-recette>

== Dérive IaC et idempotence

Tâche `mise run lab:idempotence-proof` : `tofu plan -detailed-exitcode` sur
`2-network` et `3-firewall`, puis relance complète de `network.yml`,
`firewall.yml`, `dc.yml` (M4~T3) et `files.yml` (M5~T2).

#preuve("idempotence-verify.txt", [Absence de dérive OpenTofu et idempotence
  Ansible (`changed=0`)]) <preuve-idempotence>

#todo[extraits de journaux (SIEM01, mission~7)]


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

  [A1], [Contrôleur de domaine (Samba AD + DNS)], [Serveur Linux],    [Informatique], [4], [4], [4],
  [A2], [Serveur de fichiers Samba (remplace le NAS)], [Serveur Linux], [Tous],        [4], [4], [4],
  [A3], [Postes de travail Ubuntu Desktop],      [Poste de travail],   [Tous],         [2], [3], [2],
  [A4], [FW01 (VM Debian 13, nftables)],         [Pare-feu / routeur], [Informatique], [3], [4], [4],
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
  [D8],  [Configurations (pare-feu, annuaire, scripts)],
         [FW01, DC01 ; dépôt GitHub et copie sur ADMIN01],
         [Haute (reconstruction)], [Informatique],
  [D9],  [Journaux d'événements],
         [DC, FS01, postes, FW01 ; copie centralisée sur SIEM01],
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
         [Panne DC, saturation disque, panne FW01 ou OVS],
  [M7],  [Fraude par ingénierie sociale], [D2, A7],
         [Faux courriel fournisseur de changement de RIB ou faux virement],
  [M8],  [Clés USB et supports amovibles], [A3, D4],
         [Clé USB infectée reçue d'un client],
  [M9],  [Sinistre physique], [A1, A2, A8],
         [Dégât des eaux ou coupure électrique touchant la salle serveurs],
  [M10], [Failles non corrigées], [A1, A2, A3, A4, A5],
         [Faille connue non corrigée sur Samba, Debian, Ubuntu ou FW01],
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
=== Matrice des risques (`R1`–`R17`) <tab-matrice-risques>

#matrice-risques()

=== Plan de traitement priorisé (mesures 1 à 17) <tab-plan-traitement>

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
  [Accepté], [FW01 et OVS uniques (R10)],
  [Point de défaillance unique],
  [Configuration décrite en code (IaC) : remise en service rapide],
  [Accepté], [Clés USB (R13)],
  [Usage ponctuel],
  [Antivirus et absence de droits admin sur les postes],
  [Accepté], [Sinistre physique (R14)],
  [Interruption acceptée, pas la perte de données],
  [Copie hors site des sauvegardes et des scripts],
  [Réduit], [Ransomware (R1) / phishing (R3)],
  [Aucune mesure n'empêche à 100~% un clic utilisateur],
  [Défense en profondeur et réinstallation rapide par scripts],
  [Réduit], [Dépôt de scripts et secrets hors Git],
  [Dépendance au dépôt et aux fichiers de secrets locaux (`infra/ansible/secrets/`)],
  [Copies GitHub + ADMIN01, historique Git ; sauvegarde chiffrée des secrets hors du poste de déploiement],
  [Réduit], [MFA],
  [Non applicable à l'ouverture de session du domaine sur les postes],
  [Imposée à l'accès distant, prévue sur ADMIN01 ; politique mots de passe et comptes nominatifs],
  [Réduit], [Compte volé utilisé de l'extérieur (R16)],
  [Phishing qui relaie le code en temps réel ; téléphone enregistré par un autre avant le titulaire],
  [Lecture seule, un seul service, alertes SIEM01, enregistrement devant l'informatique ; piste : clés FIDO2],
  [Réduit], [Exfiltration HTTPS (R7)],
  [Trafic chiffré non inspecté par FW01],
  [Alertes volumes sortants (SIEM01), clause de confidentialité],
  [Réduit], [Fraude au RIB (R12)],
  [Repose aussi sur une procédure humaine],
  [Droits restreints et traçabilité sur le fichier fournisseurs],
  [Réduit], [Données révélées par l'assistant (R17)],
  [Un document rangé dans le mauvais partage ; IA01 contient une copie de tous les partages],
  [Droits tirés de la matrice et contrôlés à chaque question, volume chiffré],
  [Hors périmètre], [Commerciaux itinérants],
  [Sécurité des portables hors locaux, accès réseau complet par VPN],
  [Accès aux fichiers par Nextcloud (mesure~16)],
)


// ------------------------------------------------------------------
== Matrice détaillée des flux réseau (mission 2) <annexe-flux>
// ------------------------------------------------------------------
=== Flux autorisés (`F1`–`F38`) <tab-flux-ouverts>

#tableau(
  (auto, 2cm, 2.3cm, 3.6cm, 1fr, 1.6cm),
  ([\#], [Source], [Destination], [Service (port)], [Justification], [Risque lié]),
  taille: petit,
  marge: 4pt,

  [F1],  [POSTES],   [DC01],     [DNS (53 TCP/UDP)], [Résolution de noms, localisation du DC], [—],
  [F2],  [POSTES],   [DC01],     [Kerberos (88), kpasswd (464) TCP/UDP], [Authentification, changement de mot de passe], [R3],
  [F3],  [POSTES],   [DC01],     [LDAP (389 TCP/UDP), GC (3268 TCP)], [Lecture de l'annuaire], [—],
  [F4],  [POSTES],   [DC01],     [SMB (445 TCP)], [Partages SYSVOL et NETLOGON du domaine], [—],
  [F5],  [—],        [—],        [*Supprimé*], [RPC (135 + 49152–65535) inutile pour des postes Linux : jonction par LDAP et Kerberos], [R2],
  [F6],  [POSTES],   [DC01],     [NTP (123 UDP)], [Synchronisation horaire (Kerberos)], [—],
  [F7],  [POSTES],   [FS01],     [SMB (445 TCP)], [Accès aux partages], [R1, R4],
  [F8],  [POSTES],   [Internet], [HTTP/HTTPS (80, 443 TCP)], [Navigation, mises à jour Ubuntu], [R7],
  [F9],  [DC01],     [FW01],     [DNS (53), NTP (123)], [Redirection DNS et heure externe], [—],
  [F10], [SERVEURS], [Internet], [HTTPS (443 TCP)], [Mises à jour Debian et base Wazuh], [R7, R15],
  [F11], [ADMIN],    [SERVEURS], [SSH (22 TCP)], [Administration distante depuis ADMIN01 (et Ansible)], [R5],
  [F12], [ADMIN],    [DC01],     [DNS (53 TCP/UDP)], [Résolution interne (ADMIN01 hors domaine)], [—],
  [F13], [ADMIN],    [FW01],     [SSH (22)], [Administration du pare-feu], [—],
  [F14], [ADMIN],    [OVS],      [SSH (22)], [Administration du commutateur], [—],
  [F15], [BACKUP01], [FS01, DC01], [SMB (445 TCP)], [Sauvegarde en mode « pull » (fichiers + état système AD)], [R6],
  [F16], [POSTES],   [FW01],     [DHCP (67/68 UDP)], [Attribution d'adresse aux postes], [—],
  [F17], [BACKUP01], [Internet], [HTTPS (443 TCP)], [Mises à jour Debian, téléchargement de Backrest (GitHub)], [—],
  [F18], [ADMIN],    [Internet], [HTTPS (443 TCP)], [Mises à jour Debian/Wazuh (`SORTIE_ADMIN`) et GitHub], [—],
  [F19], [BACKUP01, OVS], [FW01], [DNS (53 TCP/UDP)], [Résolution sans dépendre de l'AD], [R6],
  [F20], [FW01],     [Internet], [HTTPS (443), DNS (53), NTP (123)], [Mises à jour de FW01, DNS et NTP], [R15],
  [F21], [ADMIN],    [POSTES],   [SSH (22 TCP)], [*Temporaire* : configuration des postes depuis la zone ADMIN], [R2, R5],
  [F22], [ADMIN01],  [BACKUP01], [SSH (22 TCP)], [*Temporaire* : configuration BACKUP01 (seule exception à X7)], [R6],
  [F23], [POSTES],   [SIEM01],   [Wazuh (1514, 1515 TCP)], [Envoi journaux des postes], [R7, R12],
  [F24], [BACKUP01], [SIEM01],   [Wazuh (1514, 1515 TCP)], [Envoi journaux BACKUP01 (initié par BACKUP01)], [R6],
  [F25], [ADMIN],    [SIEM01],   [HTTPS (443), SSH (22), Wazuh (1514, 1515)], [Console Wazuh, admin SIEM01, agents ADMIN/OVS], [R5, R7, R12],
  [F26], [FW01],     [SIEM01],   [Syslog (514 UDP)], [Envoi journaux pare-feu], [R7],
  [F27], [FS01],     [DC01],     [RPC (135 + 49152–65535 TCP)], [Échanges de winbind avec le contrôleur de domaine ; interne au VLAN~20, ouvert à FS01 seul par le pare-feu local de DC01], [R2],
  [F28], [ADMIN, POSTES, BACKUP01, FW01, DMZ], [SUPERVISION01], [Zabbix (10051 TCP)], [Mesures des agents (initiées par les agents, chiffrées)], [—],
  [F29], [ADMIN],    [SUPERVISION01], [HTTPS (443 TCP)], [Console de supervision], [—],
  [F30], [WAN],      [PORTAIL01], [HTTPS (443 TCP)], [Accès distant ; seule redirection de FW01], [R16],
  [F31], [PORTAIL01], [NEXTCLOUD01], [HTTPS (443 TCP)], [Même VLAN : filtré par le pare-feu local de NEXTCLOUD01], [R16],
  [F32], [NEXTCLOUD01], [DC01],  [LDAPS (636 TCP)], [Mot de passe des visiteurs], [R3, R16],
  [F33], [NEXTCLOUD01], [FS01],  [SMB (445 TCP)], [Partages ouverts avec le compte du visiteur], [R4, R16],
  [F34], [DMZ],      [Internet], [HTTPS (443 TCP)], [Mises à jour Debian, Nextcloud et agent Wazuh], [R15],
  [F35], [DMZ],      [FW01],     [DNS (53 TCP/UDP), NTP (123 UDP)], [Noms et heure (codes à usage unique)], [—],
  [F36], [ADMIN],    [DMZ],      [SSH (22 TCP)], [Administration de PORTAIL01 et NEXTCLOUD01], [R5],
  [F37], [DMZ],      [SIEM01],   [Wazuh (1514, 1515 TCP)], [Envoi journaux de l'accès distant], [R16],
  [F38], [POSTES],   [IA01],     [HTTPS (443 TCP)], [Questions à l'assistant], [R17],
)

=== Flux explicitement refusés (`X1`–`X9`) <tab-flux-refuses>

#tableau(
  (auto, auto, auto, auto, 1fr),
  ([\#], [Source], [Destination], [Service], [Pourquoi c'est interdit]),
  taille: petit,

  [X1], [WAN],        [Toute zone interne], [Tout], [Aucune machine interne exposée (sujet) ; seule exception, le portail en DMZ (F30)],
  [X2], [WAN],        [FW01],               [SSH], [Administration uniquement depuis ADMIN],
  [X3], [POSTES],     [SERVEURS],           [SSH], [Empêche administration et rebond depuis un poste (R2)],
  [X4], [POSTES],     [ADMIN],              [Tout], [Zone faible confiance isolée de ADMIN],
  [X5], [POSTES],     [Internet],           [DNS (53)], [DNS forcé via DC01 (anti-exfiltration)],
  [X6], [SERVEURS],   [Internet],           [Tout sauf 443], [Un serveur ne navigue pas (R7)],
  [X7], [Toute zone], [SAUVEGARDE],         [Tout], [Seul BACKUP01 initie les connexions (R6 ; exception temporaire F22)],
  [X8], [SERVEURS],   [POSTES],             [Tout], [Un serveur n'initie pas de connexion vers un poste],
  [X9], [DMZ],        [Toute zone interne], [Tout sauf F28, F32, F33, F37], [Une machine compromise en DMZ ne doit pas servir de rebond (R16)],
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
