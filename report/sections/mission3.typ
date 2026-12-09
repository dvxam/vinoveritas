// ==================================================================
// Mission 3 -- Sécurisation réseau
//
// Questions encore ouvertes (à trancher avant le rendu) :
//   - tests SIEM01 (F23 à F26) reportés en mission 7
// Tranché : les réseaux libvirt laissent passer les trames 802.1Q ;
// DHCP des postes sur pfSense, sans bail réservé ; fichiers .link nommés
// 10-<segment>.link ; SSH de pfSense en « Public Key Only » dès l'amorçage.
// ==================================================================
#import "../macros.typ": *
#import "../tracabilite.typ": *

= Mission 3 -- Sécurisation réseau <m3>


// ------------------------------------------------------------------
== Démarche
// ------------------------------------------------------------------
Cette mission met en œuvre l'architecture de la mission~2 selon la méthode
IaC (#section(<ctx-iac>)) : création des réseaux libvirt (`2-network/`),
déploiement d'Open vSwitch et de pfSense (`3-pfsense/`), traduction de la
matrice des flux en règles commentées, restriction des accès
d'administration, puis tests autorisé/refusé et relevé des écarts.


// ------------------------------------------------------------------
== Création des réseaux virtuels <m3-reseaux>
// ------------------------------------------------------------------
Les réseaux virtuels (hôte GCP en #section(<m2-hote>), câblage et VLAN en
#section(<m2-cablage>)) sont créés par OpenTofu avant les VM : le réseau
`nat` (`192.168.206.0/24`, passerelle `.1` et DHCP sur l'hôte) et les sept
segments isolés. Le réseau `default` de libvirt reste inactif.

- *Adresses MAC fixes* (`02:50:00:00:<VLAN>:<machine>`, ex. `:20:10` pour
  DC01) : elles survivent aux reconstructions et garantissent le nommage des
  cartes d'OVS.
- *Ordre de déploiement* : réseaux et VM OVS (`mise run network:apply`),
  puis les autres VM (cloud-init sur Debian, `autounattend.xml` sur Windows,
  console + amorçage sur pfSense), démarrage dans l'ordre pfSense → OVS →
  autres machines, puis configuration Ansible (vers OVS et pfSense depuis le
  poste d'administration, vers Windows depuis ADMIN01 via F11).
- *Liens temporaires sur `nat`* : pendant la construction, ADMIN01 (`.10`),
  OVS (`.2`) et SIEM01 (`.30`) gardent une carte sur `nat` pour les paquets
  et l'accès initial, avec une route vers `10.50.0.0/16` via pfSense. Les VM
  Windows n'ont aucun lien temporaire. Ces cartes sont retirées en fin de
  déploiement (T22) ; seul le WAN de pfSense reste sur `nat`.

#capture("m3-01-libvirt-reseaux.png", [Réseaux libvirt dans Cockpit : `nat`
  en NAT, segments isolés])
#capture("m3-02-libvirt-pfsense-cartes.png", [Disques et cartes réseau de pfSense :
  disque 16 Gio, ISO d'installation et d'amorçage, cartes `nat` et `seg-trunk` à
  MAC fixes])


// ------------------------------------------------------------------
== Déploiement d'Open vSwitch
// ------------------------------------------------------------------
- VM Debian~13 dédiée (`openvswitch-switch`), dotée d'une carte par segment
  (#section(<m2-cablage>)).
- Un fichier systemd `.link` par carte associe son adresse MAC au nom de son
  segment (`seg-trunk`, `seg-admin`…), ce qui évite les noms PCI variables ;
  `systemd-networkd` active ces cartes sans adresse IP.
- Le rôle Ansible `ovs` crée de façon idempotente le pont `br0` (persistant
  dans la base OVS) : `seg-trunk` en trunk, un port d'accès par segment dans
  son VLAN, et une interface interne `mgmt` (VLAN~10, `10.50.10.2/24`, route
  `10.50.0.0/16` via `10.50.10.1`).
- Contrôle en lecture seule (`verify.yml`, revérifié après redémarrage) :
  réseaux libvirt actifs, aucune IP hôte sur les segments, tous les ports et
  VLAN conformes sur `br0` (#ref(<preuve-reseau>), #section(<annexe-preuves>) ;
  extraits OpenTofu/OVS en #section(<annexe-reseau>)).

#capture("m3-03a-cockpit-ovs.png", [VM OVS en marche dans Cockpit, avec le
  pool de disques et les réseaux de l'hôte])
#capture("m3-03-libvirt-ovs-cartes.png", [Disques et cartes réseau d'OVS : 0,45 Gio
  écrits sur 8 Gio (l'image Debian sert de base), une carte par segment, MAC fixes])
#capture("m3-04-ovs-vsctl-show.png", [Configuration d'OVS])


// ------------------------------------------------------------------
== Déploiement de pfSense
// ------------------------------------------------------------------
pfSense CE 2.7.2 (2 vCPU, 2~Go, deux cartes e1000 `em0`/`em1`, ACPI et APIC
activés pour FreeBSD sur q35) est installé à la console. En fin
d'installation, une commande (`bootstrap.sh`, sur l'ISO `BOOTSTRAP`) copie
directement un `config.xml` minimal dans `/cf/conf/config.xml` — WAN DHCP,
VLAN~10 `10.50.10.1`, SSH par clé seule — avant le premier redémarrage.

Le rôle Ansible `pfsense` (`pfsensible.core`) déploie ensuite toute la
configuration en passant par l'interface `mgmt` d'OVS dans le VLAN~10 (F13),
à partir du plan d'adressage unique (#section(<m2-ip>)) :
- *Interfaces* : WAN (`em0`, DHCP, MTU 1460) et les quatre interfaces VLAN
  sur le trunk `em1` (`em1.10` à `em1.40`) ;
- *DHCP* sur POSTES uniquement (`.100`–`.199`, DNS = DC01, domaine
  `vinoveritas.local`), sans bail réservé (CLIENT01 s'enregistre dans le DNS
  de DC01 une fois joint au domaine) ;
- *Résolveur DNS* (Unbound) : actif sur ADMIN, SERVEURS et SAUVEGARDE, fermé
  sur POSTES (X5), et filtré aux seuls DC01 (F9), OVS et BACKUP01 (F19) ;
- *NTP* (serveur pour DC01, F9), *NAT sortant* automatique sans redirection
  de port (X1), et *syslog* (pare-feu, système, authentification) vers
  SIEM01 (`10.50.20.30:514`, F26).

#capture("m3-04a-cockpit-pfsense.png", [VM pfSense dans Cockpit après amorçage :
  2 vCPU, 2 Gio, WAN en DHCP, ADMIN sur `em1.10` en `10.50.10.1`, SSH actif])
#capture("m3-05-pfsense-interfaces.png", [Affectation des interfaces])
#capture("m3-06-pfsense-dhcp.png", [Serveur DHCP des postes])
#capture("m3-07-pfsense-dashboard.png", [Tableau de bord pfSense])


// ------------------------------------------------------------------
== Politique de filtrage <m3-filtrage>
// ------------------------------------------------------------------
La matrice de la mission~2 (#section(<m2-flux>)) est traduite directement en
règles pfSense selon quatre principes :
- *refus par défaut journalisé* sur chaque interface (les flux X1–X8 n'ont
  pas de règle dédiée ; les règles « allow all » d'usine sont supprimées) ;
- *une règle = un flux autorisé*, posée sur l'interface d'entrée et nommée
  avec son identifiant (`F7 SMB FS01`…) ;
- *règles temporaires* (F21, F22) créées désactivées et activées uniquement
  le temps d'une intervention ;
- *alias* pour éviter les adresses et ports en dur :

#tableau(
  (4.2cm, 1fr, 2.4cm),
  ([Alias], [Contenu], [Utilisé par]),
  taille: petit,

  [`DC01`, `FS01`, `SIEM01`, `ADMIN01`, `OVS`, `BACKUP01`],
  [Adresse de chaque machine],                                   [Toutes les zones],
  [`BACKUP_SOURCES`], [DC01 et FS01],                            [F15],
  [`PRIVATE_NETS`],   [`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`],
  [Règles « Internet » (destination = `!PRIVATE_NETS`)],
  [`SORTIE_ADMIN`],
  [`deb.debian.org`, `security.debian.org`, `github.com`,
   `packages.wazuh.com`],                                        [F18],
  [`AD_TCP`],         [53, 88, 464, 389, 3268, 445, 135, 49152–65535], [F1–F5],
  [`AD_UDP`],         [53, 88, 464, 389, 123],                   [F1–F3, F6],
  [`WEB`],            [80, 443],                                 [F8],
  [`ADMIN_SERVERS`],  [3389, 5986],                              [F11],
  [`WAZUH_AGENT`],    [1514, 1515],                              [F23, F24],
  [`SIEM_ADMIN`],     [443, 22, 1514, 1515],                     [F25],
)

Écrire « Internet » comme `!PRIVATE_NETS` empêche aussi les machines
internes de joindre le réseau privé de l'école.

Points particuliers de la mise en œuvre par interface (détail dans la
matrice #section(<m2-flux>) et sur les captures ci-dessous) :
- *WAN* : aucune règle d'autorisation, « Block private/bogon networks »
  activés (X1, X2) ; F20 et F26, émis par pfSense lui-même, passent sans
  règle d'interface.
- *POSTES* : le DHCP (F16) est ouvert automatiquement par pfSense ; X5 (DNS
  externe) est doublement bloqué (pas de règle vers 53 hors DC01, Unbound
  fermé sur POSTES).
- *ADMIN* : F14 (ADMIN01 → OVS) reste dans le VLAN~10 sans traverser
  pfSense ; la règle « anti-lockout » (doublon de F13) est conservée comme
  filet de sécurité pendant la construction (#section(<m3-acces>)).
- *SAUVEGARDE* : les règles F15, F17, F19 et F24 sont en place, mais non
  testées tant que BACKUP01 n'est pas déployé.

#capture("m3-08-pfsense-alias.png", [Alias])
#capture("m3-09-regles-postes.png", [Règles de l'interface POSTES])
#capture("m3-10-regles-serveurs.png", [Règles de l'interface SERVEURS])
#capture("m3-11-regles-admin.png", [Règles de l'interface ADMIN])
#capture("m3-12-regles-sauvegarde.png", [Règles de l'interface SAUVEGARDE])
#capture("m3-13-regles-wan.png", [Règles de l'interface WAN])

=== Contrôle de la configuration

Le contrôle `verify.yml` du rôle `pfsense` vérifie en lecture seule le WAN
(adresse et route par défaut), les passerelles VLAN, le DHCP et Unbound, la
présence de chaque règle active (et l'absence de F21, F22 et des règles
« allow all »), le NAT sortant, SSH par clé seule et l'envoi syslog vers
SIEM01 (#ref(<preuve-pfsense>), #section(<annexe-preuves>) ; extraits
Ansible en #section(<annexe-pfsense>)). Un contrôle complémentaire depuis
ADMIN01 validera l'accès F13 et le refus du DNS pfSense pour ADMIN01
(réservé à OVS).


// ------------------------------------------------------------------
== Contrôle des accès d'administration <m3-acces>
// ------------------------------------------------------------------
#tableau(
  (3cm, 1fr, auto),
  ([Accès], [Mesure], [Flux]),
  taille: petit,

  [Interface web de pfSense],
  [HTTPS uniquement ; joignable seulement depuis ADMIN (F13)],
  [F13, X2],

  [SSH de pfSense],
  [Depuis ADMIN uniquement ; clé seule (« Public Key Only », vérifié par
   `PasswordAuthentication no`)],
  [F13],

  [Comptes pfSense],
  [Mot de passe par défaut remplacé par un mot de passe aléatoire stocké
   hors du dépôt],
  [—],

  [SSH d'OVS],
  [Clé seule (`PasswordAuthentication no`, vérifié via `sshd -T`) ; après
   retrait du lien temporaire, joignable uniquement sur `mgmt` (VLAN~10)],
  [F14],

  [RDP et WinRM des serveurs],
  [Ouverts au seul réseau ADMIN dans pfSense (F11, refusés aux postes X3)
   *et* dans le pare-feu Windows de chaque serveur (`10.50.10.0/24`)],
  [F11, X3],
)

Cette double barrière (pfSense + pare-feu Windows) empêche aussi une machine
compromise de la zone SERVEURS d'ouvrir RDP ou WinRM sur ses voisines
(#section(<m3-lateral>)).

#capture("m3-14-pfsense-admin-access.png", [Accès d'administration de pfSense])
#capture("m3-15-pfsense-users.png", [Comptes pfSense])


// ------------------------------------------------------------------
== Tests autorisé / refusé <m3-tests>
// ------------------------------------------------------------------
Commandes utilisées : `Test-NetConnection <ip> -Port <port>` (Windows),
`nc -zv <ip> <port>` (Debian) et `Resolve-DnsName` (DNS).

#barre-avancement(mission: 3)

Voir le #link(<annexe-tests-m3>)[tableau détaillé des tests de flux (`T1`–`T24`)]
en #section(<annexe-tests-m3>) ainsi que le cahier de recette global
(#section(<m8-recette>)). Les tests SIEM01 (F23 à F26)
sont réalisés en mission~7, et `ansible/scripts/trigger-events.sh` génère
des flux refusés (SMB, LDAP, MS-SQL depuis ADMIN01 et scan de ports) pour
vérifier leur remontée dans Wazuh.

#capture("m3-16-tests-admin01.png", [Tests depuis ADMIN01 : IP `10.50.10.10/24`
  (sans lien `nat`), flux autorisés F13/T14 et F14, DNS pfSense refusé F19/T23,
  Ansible installé ; preuve complète en #ref(<preuve-admin>)])
#capture("m3-18-pfsense-logs.png", [Blocage dans les journaux de pfSense])
#capture("m3-19-nmap-wan.png", [Scan depuis le réseau de l'« école »])
#capture("m3-20-pfsense-verify.png", [Contrôles automatiques])


// ------------------------------------------------------------------
== Communications latérales <m3-lateral>
// ------------------------------------------------------------------
- *Entre zones* : filtrées par pfSense ; T5 à T12 confirment qu'un poste ne
  joint ni l'administration des serveurs, ni ADMIN, ni SAUVEGARDE.
- *Dans une même zone* : trafic non vu par pfSense (DC01, FS01 et SIEM01
  dans le VLAN~20 ; postes entre eux dans le VLAN~30, non testé avec un seul
  poste).
- *Compensation* : pare-feu Windows limitant déjà RDP/WinRM à ADMIN (durci
  par GPO en mission~6) et nftables sur SIEM01. Piste : filtrage dans OVS.

#tests-flux(3, groupe: "lateral")


// ------------------------------------------------------------------
== Sorties Internet
// ------------------------------------------------------------------
Les sorties autorisées suivent la matrice (#section(<m2-flux>) : F8 sur
POSTES, F10 sur SERVEURS, F18 restreint à `SORTIE_ADMIN` sur ADMIN, F17 sur
SAUVEGARDE, F20 sur pfSense). Trois points d'attention à l'usage :
- *Port 443 uniquement sur les serveurs et Debian* : les sources APT doivent
  être en `https://`.
- *HTTPS non inspecté* : risque résiduel d'exfiltration traité en
  #section(<m1-residuels>) (pistes : proxy Squid + alertes SIEM01).
- *Liens temporaires* : tant qu'ils restent en place, ADMIN01, OVS et SIEM01
  sortent par `nat` en contournant pfSense (#section(<m3-reseaux>)).


// ------------------------------------------------------------------
== Écarts et risques résiduels
// ------------------------------------------------------------------
#tableau(
  (4.4cm, 5cm, 1fr),
  ([Écart], [Conséquence], [Correction ou compensation]),
  taille: petit,
  marge: 4pt,

  [Liens temporaires d'ADMIN01, OVS et SIEM01 encore en place],
  [Leur sortie Internet contourne pfSense],
  [Basculer la route par défaut sur pfSense, retirer les liens, test T22],

  [Flux refusés sans règle explicite],
  [Les journaux citent la règle par défaut au lieu du numéro X],
  [Tests et tableau de bord « Réseau » de Wazuh],

  [Trunk OVS non limité aux VLAN 10 à 40],
  [Un VLAN inattendu venant de pfSense passerait],
  [Ajouter `trunks=10,20,30,40` au port `seg-trunk`],

  [Règle « anti-lockout » gardée],
  [Doublon de F13, sans ouverture supplémentaire],
  [Désactiver une fois la construction terminée],

  [Compte `admin` sur pfSense, `root` sur OVS],
  [Pas de traçabilité nominative],
  [Créer des comptes nominatifs comme sur l'AD (R5)],

  [Certificat WinRM des serveurs non vérifié par Ansible],
  [Une usurpation de DC01 ne serait pas détectée],
  [Copier les certificats sur ADMIN01 (`ansible_winrm_ca_trust_path`)],

  [Pas d'ICMP vers pfSense (absent de la matrice)],
  [`ping` de la passerelle échoue, diagnostic moins simple],
  [Accepté : `nc` sert aux tests],
)
