// ==================================================================
// Mission 3 -- Sécurisation réseau
//
// Questions encore ouvertes (à trancher avant le rendu) :
//   - tests SIEM01 (F23 à F26) reportés en mission 7
// Tranché : les réseaux libvirt laissent passer les trames 802.1Q ;
// DHCP des postes sur FW01 (Kea), seule réservation : CLIENT01 ; fichiers
// .link nommés 10-<segment>.link ; SSH de FW01 par clé seule, sur
// l'interface ADMIN uniquement.
// ==================================================================
#import "../macros.typ": *
#import "../tracabilite.typ": *

= Mission 3 -- Sécurisation réseau <m3>


// ------------------------------------------------------------------
== Démarche
// ------------------------------------------------------------------
Cette mission met en œuvre l'architecture de la mission~2 selon la méthode
IaC (#section(<ctx-iac>)) : création des réseaux libvirt (`2-network/`),
déploiement d'Open vSwitch, puis du pare-feu FW01 (`3-firewall/`),
traduction de la matrice des flux en règles nftables commentées,
restriction des accès d'administration, puis tests autorisé/refusé et
relevé des écarts.


// ------------------------------------------------------------------
== Création des réseaux virtuels <m3-reseaux>
// ------------------------------------------------------------------
Les réseaux virtuels (hôte GCP en #section(<m2-hote>), câblage et VLAN en
#section(<m2-cablage>)) sont créés par OpenTofu avant les VM : le réseau
`nat` (`192.168.206.0/24`, passerelle `.1` et DHCP sur l'hôte) et les dix
segments isolés. Le réseau `default` de libvirt reste inactif.

- *Adresses MAC fixes* (`02:50:00:00:<VLAN>:<machine>`, ex. `:20:10` pour
  DC01) : elles survivent aux reconstructions et garantissent le nommage des
  cartes d'OVS et de FW01.
- *Ordre de déploiement* : réseaux et VM OVS (`mise run up network`), puis
  FW01 (`firewall`), ADMIN01 (`admin`), DC01 (`dc`), FS01 (`files`),
  CLIENT01 (`client`), SUPERVISION01 (`supervision`), SIEM01 (`siem`),
  BACKUP01 (`backup`), PORTAIL01 et NEXTCLOUD01 (`nextcloud`), puis IA01 (`ia`). Toutes les VM partent d'une image
  cloud (Debian~13, Ubuntu 26.04 pour CLIENT01) configurée par cloud-init,
  puis par Ansible depuis le poste d'administration, en passant par
  l'interface `mgmt` d'OVS dans la zone ADMIN.
- *Liens temporaires sur `nat`* : pendant la construction, OVS (`.2`) et
  SIEM01 (`.30`) gardent une carte sur `nat` pour les paquets et l'accès
  initial, avec une route vers `10.50.0.0/16` via FW01. Ces cartes sont
  retirées en fin de déploiement (T22) ; seul le WAN de FW01 reste sur
  `nat`.

#capture("m3-01-libvirt-reseaux.png", [Réseaux libvirt dans Cockpit : `nat`
  en NAT, segments isolés])
#capture("m3-02-machines.png", [Les neuf VM du labo allumées, avec leur VLAN et
  leur adresse])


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
#capture("m3-04-ovs-br0.png", [Pont `br0` d'OVS : un port par machine dans son
  VLAN, trunk vers FW01, tous les ports conformes au dépôt])


// ------------------------------------------------------------------
== Déploiement de FW01 <m3-fw01>
// ------------------------------------------------------------------
FW01 est une VM Debian~13 (2 vCPU, 1~Go) à deux cartes, nommées par
cloud-init à partir de leur adresse MAC : `wan` sur le réseau `nat` (DHCP
de l'« école ») et `trunk` sur `seg-trunk`. Cloud-init crée aussi les
cinq interfaces VLAN du trunk, nommées d'après leur zone et portant la
passerelle `.1` de chacune (`admin`, `serveurs`, `postes`, `sauvegarde`,
`dmz`). FW01 est donc joignable dès le premier démarrage depuis la zone ADMIN,
sans installation à la console.

Le rôle Ansible `firewall` déploie ensuite le reste, à partir du plan
d'adressage unique (#section(<m2-ip>)) :
- *Routage* entre les zones (`net.ipv4.ip_forward`) et *NAT sortant*
  (`masquerade`) sur `wan`, avec une seule redirection de port, 443 vers
  PORTAIL01 (F30) ;
- *DHCP* (Kea) sur POSTES uniquement (`.100`–`.199`, DNS = DC01, domaine
  `vinoveritas.local`), avec une seule réservation, celle de CLIENT01
  (#section(<m2-ip>)) ;
- *Résolveur DNS* (Unbound) : à l'écoute sur ADMIN, SERVEURS et
  SAUVEGARDE, fermé sur POSTES (X5), et réservé à DC01 (F9), OVS et
  BACKUP01 (F19) ;
- *NTP* (chrony, serveur pour DC01, F9) et *journaux* (noyau, dont les
  refus du pare-feu, et authentification) envoyés par rsyslog à SIEM01
  (`10.50.20.30:514`, F26) ;
- *SSH* par clé seule, à l'écoute sur `10.50.10.1` uniquement (F13, X2).
  Pas d'interface web : la configuration est entièrement décrite en code.

#capture("m3-04a-cockpit-fw01.png", [VM FW01 dans Cockpit : 2 vCPU, 1 Gio,
  cartes `nat` et `seg-trunk` à MAC fixes])


// ------------------------------------------------------------------
== Politique de filtrage <m3-filtrage>
// ------------------------------------------------------------------
La matrice de la mission~2 (#section(<m2-flux>)) est traduite directement en
règles nftables (table `inet filter`) selon quatre principes :
- *refus par défaut journalisé* : les chaînes `input` et `forward` ont la
  politique `drop` et finissent par une règle `log` (préfixe `fw01 drop`) ;
  les flux X1–X9 n'ont pas de règle dédiée ;
- *une règle = un flux autorisé*, posée sur l'interface d'entrée et
  commentée avec son identifiant (`F7 SMB FS01`…) : `nft list ruleset` se
  lit avec la matrice à côté ;
- *règles temporaires* (F21, F22) absentes par défaut : `mise run
  firewall:open-f21` les ajoute le temps d'une intervention,
  `firewall:close` les retire ;
- *variables* (`define`) et un *ensemble nommé* pour éviter les adresses
  et ports en dur ; les variables sont tirées du plan d'adressage commun :

#tableau(
  (4.2cm, 1fr, 2.4cm),
  ([Variable ou ensemble], [Contenu], [Utilisé par]),
  taille: petit,

  [`$DC01`, `$FS01`, `$SIEM01`, `$SUPERVISION01`, `$ADMIN01`, `$OVS`, `$BACKUP01`, `$PORTAIL01`, `$NEXTCLOUD01`, `$IA01`],
  [Adresse de chaque machine],                                   [Toutes les zones],
  [`$NET_ADMIN`, `$NET_SERVEURS`, `$NET_POSTES`, `$NET_SAUVEGARDE`],
  [Réseau de chaque zone],                                       [F11, F21…],
  [`$PRIVATE_NETS`],   [`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`],
  [Règles « Internet » (`ip daddr != $PRIVATE_NETS`)],
  [`@sortie_admin`],
  [Adresses de `deb.debian.org`, `security.debian.org`, `github.com`,
   `packages.wazuh.com`, relevées chaque minute],      [F18],
  [`$AD_TCP`],         [53, 88, 464, 389, 3268, 445],            [F1–F4],
  [`$AD_UDP`],         [53, 88, 464, 389, 123],                  [F1–F3, F6],
  [`$WAZUH_AGENT`],    [1514, 1515],                             [F23, F24, F37],
  [`$SIEM_ADMIN`],     [443, 22, 1514, 1515],                    [F25],
  [`$ZABBIX_SERVER`],  [10051],                                  [F28],
)

Écrire « Internet » comme `oifname "wan" ip daddr != $PRIVATE_NETS` empêche aussi les
machines internes de joindre le réseau privé de l'école. nftables ne résout
pas les noms : l'ensemble `@sortie_admin` est rempli par un service
systemd (`fw01-sortie-admin`, minuterie d'une minute) qui résout les quatre
noms auprès d'Unbound, comme ADMIN01 à travers DC01. Les miroirs passent par un
CDN dont les adresses tournent : chaque adresse relevée est gardée 24~heures, et
Unbound garde ses réponses au moins 5~minutes.

Points particuliers de la mise en œuvre (détail dans la matrice
#section(<m2-flux>)) :
- *WAN* : aucune règle d'entrée vers FW01 lui-même ; en dehors du trafic de
  retour (`ct state established,related`), seul le port 443 passe, vers
  PORTAIL01, et seulement par la redirection (`ct status dnat`, F30) (X1, X2). F20 et F26, émis par
  FW01 lui-même, sortent par la chaîne `output`, ouverte.
- *POSTES* : le DHCP (F16) est ouvert dans la chaîne `input` ; X5 (DNS
  externe) est doublement bloqué (pas de règle vers 53 hors DC01, Unbound
  n'écoute pas sur POSTES).
- *ADMIN* : F14 (ADMIN01 → OVS) reste dans le VLAN~10 sans traverser FW01.
  Il n'y a pas de règle « anti-lockout » : F13 est la seule porte, et
  Ansible passe par elle.
- *SAUVEGARDE* : les règles F15, F17 et F19 sont testées depuis BACKUP01
  (`T17`, `T18`) ; F24 attend l'agent Wazuh de BACKUP01.

=== Contrôle de la configuration

Le contrôle `verify.yml` du rôle `firewall` vérifie en lecture seule le WAN
(adresse et route par défaut), les passerelles VLAN, le routage, le DHCP,
Unbound et chrony, la présence de chaque règle de la matrice (et l'absence
de F21 et F22), le NAT sortant, SSH par clé seule et l'envoi des journaux
vers SIEM01 (#ref(<preuve-fw01>), #section(<annexe-preuves>) ; extraits en
#section(<annexe-fw01>)). Le contrôle d'ADMIN01 valide en plus F13 depuis
la zone ADMIN et le refus du DNS de FW01 pour ADMIN01 (T14, T23).


// ------------------------------------------------------------------
== Contrôle des accès d'administration <m3-acces>
// ------------------------------------------------------------------
#tableau(
  (3cm, 1fr, auto),
  ([Accès], [Mesure], [Flux]),
  taille: petit,

  [SSH de FW01],
  [À l'écoute sur l'interface ADMIN seulement, ouvert au seul réseau ADMIN
   dans nftables ; clé seule (`PasswordAuthentication no`, vérifié par
   `sshd -T`) ; pas d'interface web],
  [F13, X2],

  [Comptes de FW01],
  [Un seul compte local (`debian`) avec clé SSH ; `root` sans mot de
   passe],
  [—],

  [SSH d'OVS],
  [Clé seule (`PasswordAuthentication no`, vérifié via `sshd -T`) ; après
   retrait du lien temporaire, joignable uniquement sur `mgmt` (VLAN~10)],
  [F14],

  [SSH des serveurs],
  [Ouvert au seul réseau ADMIN par FW01 (F11, refusé aux postes X3) *et*
   par le pare-feu local nftables de chaque serveur (`10.50.10.0/24`)],
  [F11, X3],

  [SSH des postes],
  [Fermé par FW01 hors intervention (F21 temporaire) et ouvert au seul
   réseau ADMIN par `ufw` sur le poste],
  [F21],
)

Cette double barrière (FW01 + pare-feu local) empêche aussi une machine
compromise de la zone SERVEURS d'ouvrir SSH sur ses voisines
(#section(<m3-lateral>)).


// ------------------------------------------------------------------
== Tests autorisé / refusé <m3-tests>
// ------------------------------------------------------------------
Commandes utilisées : `nc -zv <ip> <port>`, `dig` (DNS) et `curl` (web),
depuis les machines Linux de chaque zone.

#barre-avancement(mission: 3)

Voir le #link(<annexe-tests-m3>)[tableau détaillé des tests de flux (`T1`–`T24`)]
en #section(<annexe-tests-m3>) ainsi que le cahier de recette global
(#section(<m8-recette>)). Les tests portant sur les machines déployées
(FW01, OVS, ADMIN01, DC01, FS01, CLIENT01, et refus vers BACKUP01) sont exécutés et enregistrés par
`mise run lab:test-proof` (#ref(<preuve-recette>), #section(<annexe-preuves>)) ;
`T17` et `T18`, lancés depuis BACKUP01, sont enregistrés avec ses propres
contrôles (#ref(<preuve-backup>)). Les tests SIEM01 (F23 à F26) sont réalisés en
mission~7.

#capture("m3-16-tests-admin01.png", [Tests depuis ADMIN01 : flux F13/T14 et
  F14, DNS de FW01 refusé F19/T23 ; preuve complète en #ref(<preuve-admin>)])
#capture("m3-18-fw01-logs.png", [Refus dans les journaux de FW01
  (`journalctl -k --grep 'fw01 drop'`)])
#capture("m3-19-nmap-wan.png", [Scan depuis le réseau de l'« école »])


// ------------------------------------------------------------------
== Communications latérales <m3-lateral>
// ------------------------------------------------------------------
- *Entre zones* : filtrées par FW01 ; T5 à T12 confirment qu'un poste ne
  joint ni l'administration des serveurs, ni ADMIN, ni SAUVEGARDE.
- *Dans une même zone* : trafic non vu par FW01 (DC01, FS01, SIEM01 et
  SUPERVISION01 dans le VLAN~20 ; postes entre eux dans le VLAN~30, non testé
  avec un seul poste).
- *Compensation* : pare-feu local sur chaque machine, qui limite SSH à
  ADMIN (nftables sur les serveurs, `ufw` sur les postes). Piste :
  filtrage dans OVS.
- *Exception justifiée (F27)* : le pare-feu local de DC01 accepte le RPC
  (TCP 135 et 49152–65535) depuis FS01 seulement. Sans cette règle, winbind
  attendait 60~secondes à chaque redémarrage avant de se rabattre sur SMB,
  ce qui bloquait la recherche des comptes et `sudo` sur FS01 ; avec elle,
  la première recherche prend 0,17~seconde. Risque accepté : FS01 compromis
  joindrait les services RPC de DC01 (R2) ; SSH lui reste refusé (T21).

#tests-flux(3, groupe: "lateral")


// ------------------------------------------------------------------
== Sorties Internet
// ------------------------------------------------------------------
Les sorties autorisées suivent la matrice (#section(<m2-flux>) : F8 sur
POSTES, F10 sur SERVEURS, F18 restreint à `@sortie_admin` sur ADMIN, F17
sur SAUVEGARDE, F20 sur FW01). Trois points d'attention à l'usage :
- *Port 443 uniquement sur les serveurs et Debian* : les sources APT doivent
  être en `https://`.
- *HTTPS non inspecté* : risque résiduel d'exfiltration traité en
  #section(<m1-residuels>) (pistes : proxy Squid + alertes SIEM01).
- *Liens temporaires* : tant qu'ils restent en place, OVS et SIEM01 sortent
  par `nat` en contournant FW01 (#section(<m3-reseaux>)).


// ------------------------------------------------------------------
== Écarts et risques résiduels
// ------------------------------------------------------------------
#tableau(
  (4.4cm, 5cm, 1fr),
  ([Écart], [Conséquence], [Correction ou compensation]),
  taille: petit,
  marge: 4pt,

  [Liens temporaires d'OVS et SIEM01 encore en place],
  [Leur sortie Internet contourne FW01],
  [Basculer la route par défaut sur FW01, retirer les liens, test T22],

  [Flux refusés sans règle explicite],
  [Les journaux citent la chaîne (`fw01 drop input`, `fw01 drop forward`) au
   lieu du numéro X],
  [Tests et tableau de bord « Réseau » de Wazuh],

  [Trunk OVS non limité aux VLAN 10 à 40],
  [Un VLAN inattendu venant de FW01 passerait],
  [Ajouter `trunks=10,20,30,40` au port `seg-trunk`],

  [Compte `debian` sur FW01 et OVS],
  [Pas de traçabilité nominative],
  [Créer des comptes nominatifs comme sur l'AD (R5)],

  [Ensemble `@sortie_admin` complété chaque minute, adresses gardées 24~heures],
  [Une nouvelle adresse de miroir peut être refusée une minute ; une adresse de
   CDN gardée peut servir d'autres sites],
  [Accepté : APT réessaie ; relance manuelle du service possible],

  [Pas d'ICMP vers FW01 (absent de la matrice)],
  [`ping` de la passerelle échoue, diagnostic moins simple],
  [Accepté : `nc` sert aux tests],
)
