// ==================================================================
// Annexes : extraits d'infrastructure en code et sorties de contrôles
// ==================================================================
#import "../macros.typ": *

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

#todo[extraits de journaux et sorties des étapes suivantes (DC01, FS01, CLIENT01, SIEM01)]
