// ==================================================================
// Mission 2 -- Conception de l'architecture
//
// Questions encore ouvertes (à trancher avant le rendu) :
//   - plage IP du réseau de l'école (chevauchement avec 10.50.0.0/16 ?)
// Tranché : DHCP des postes sur FW01 (Kea), seule réservation : CLIENT01 ; Wazuh 4.14
// tourne sur Debian 13 (option -i de l'assistant).
//
// Les trois schémas (TikZ dans le LaTeX) sont dessinés avec CeTZ, avec
// les mêmes coordonnées en cm.
// ==================================================================
#import "../macros.typ": *
#import "@preview/cetz:0.5.3"


// ------------------------------------------------------------------
// Outils de dessin des schémas
// ------------------------------------------------------------------
// Couleurs et traits des schémas : charte.typ
#let sch = charte.jetons.schema
#let fond-externe     = sch.externe
#let fond-parefeu     = sch.parefeu
#let fond-commutateur = sch.commutateur
#let zone-admin       = sch.zones.admin
#let zone-serveur     = sch.zones.serveurs
#let zone-poste       = sch.zones.postes
#let zone-sauve       = sch.zones.sauvegarde
#let zone-dmz         = sch.zones.dmz
#let vert             = sch.ouvert
#let orange-fonce     = sch.temporaire
#let rouge            = sch.interdit

// Boîte à coins arrondis centrée en (x, y), de largeur l et de hauteur h
#let boite(x, y, l, h, corps, fond: sch.fond-boite) = {
  cetz.draw.rect((x - l / 2, y - h / 2), (x + l / 2, y + h / 2),
    radius: sch.rayon-boite, fill: fond, stroke: sch.trait-boite)
  cetz.draw.content((x, y), align(center, corps))
}

// Cadre d'une zone, de (x1, y1) à (x2, y2) ; zone : (fond, bord)
#let cadre-zone(x1, y1, x2, y2, zone) = cetz.draw.rect(
  (x1, y1), (x2, y2),
  radius: sch.rayon-zone, fill: zone.fond,
  stroke: (thickness: sch.epaisseur-zone, dash: sch.tirets-zone, paint: zone.bord),
)

// Étiquette d'un trait, sur fond blanc, accrochée par son ancre
// ("west" : à droite du point, "south" : au-dessus, "north" : en dessous)
#let etiquette(pos, corps, ancre: "west") = cetz.draw.content(
  pos, anchor: ancre,
  box(fill: white, inset: 1pt, text(size: minuscule, align(center, corps))),
)

// Styles des flux : ouvert (vert), temporaire (orange, pointillé),
// interdit (rouge)
#let ouvert     = (paint: vert, thickness: 0.8pt)
#let temporaire = (paint: orange-fonce, thickness: 0.8pt, dash: "dashed")
#let interdit   = (paint: rouge, thickness: 0.8pt)

// Flèche passant par les points donnés ; double : pointe aux deux bouts
#let fleche(..points, style: ouvert, double: false) = cetz.draw.line(
  ..points,
  stroke: style,
  mark: (
    end: ">",
    start: if double { ">" } else { none },
    fill: style.paint,
    stroke: (paint: style.paint, thickness: 0.6pt),
  ),
)

// Croix rouge sur un flux refusé
#let croix(x, y) = cetz.draw.content(
  (x, y), text(fill: rouge, size: 14.4pt, weight: "bold", sym.times),
)

// Disposition commune aux deux cartographies des flux (coordonnées en cm) :
//   - quatre zones en colonnes, centrées en x = -6.3, -2.1, 2.1, 6.3,
//     de 2,8 cm de large, entre y = 0 et y = -4.4 ;
//   - FW01 et Internet au-dessus, au centre ; la DMZ à droite de FW01 ;
//   - flux entre zones voisines : flèches horizontales entre les cadres ;
//   - flux entre zones éloignées : chemins sous les cadres.
#let decor-flux(avec-ovs: true) = {
  boite(0, 4.6, 4.2, 0.8, fond: fond-externe)[Internet / réseau école]
  boite(0, 2.8, 4.2, 0.8, fond: fond-parefeu)[*FW01*]

  cadre-zone(4.9, 1.95, 7.7, 4.6, zone-dmz)
  cetz.draw.content((6.3, 4.5), anchor: "north",
    text(size: minuscule, weight: "bold", align(center)[VLAN 60 \ DMZ]))
  boite(6.3, 3.35, 2.25, 0.6)[PORTAIL01]
  boite(6.3, 2.5, 2.25, 0.6)[NEXTCLOUD01]

  for (x, zone, titre) in (
    (-6.3, zone-admin,     [VLAN 10 \ ADMIN]),
    (-2.1, zone-serveur, [VLAN 20 \ SERVEURS]),
    ( 2.1, zone-poste,     [VLAN 30 \ POSTES]),
    ( 6.3, zone-sauve,     [VLAN 40 \ SAUVEGARDE]),
  ) {
    cadre-zone(x - 1.4, 0, x + 1.4, -4.4, zone)
    cetz.draw.content((x, -0.1), anchor: "north",
      text(size: minuscule, weight: "bold", align(center, titre)))
  }

  boite(-6.3, -1.5, 2.25, 0.7)[ADMIN01]
  if avec-ovs { boite(-6.3, -3.6, 2.25, 0.7)[OVS] }
  boite(-2.1, -1.35, 2.25, 0.5)[DC01]
  boite(-2.1, -2.05, 2.25, 0.5)[FS01]
  boite(-2.1, -2.75, 2.25, 0.5)[SIEM01]
  boite(-2.1, -3.4, 2.25, 0.5)[SUPERVISION01]
  boite(-2.1, -4.05, 2.25, 0.5)[IA01]
  boite( 2.1, -1.5, 2.25, 0.7)[CLIENT01]
  boite( 6.3, -1.5, 2.25, 0.7)[BACKUP01]
}


= Mission 2 -- Conception de l'architecture


// ------------------------------------------------------------------
== Hypothèses de départ
// ------------------------------------------------------------------
- *Architecture réseau à 2 couches* (*cœur / routage L3* assuré par FW01
  et *accès L2* assuré par Open vSwitch) : adaptée à une PME de 30 personnes
  sur site unique ; une architecture à 3 couches (cœur / distribution /
  accès) ne se justifie que sur un campus multi-bâtiments.
- *Adressage et domaine* : `10.50.0.0/16` et `vinoveritas.local`.
- *Périmètre machines* : les cinq machines du sujet (pare-feu, OVS, DC01,
  FS01, CLIENT01), sous Linux plutôt que pfSense et Windows
  (#section(<ctx-ecart>)), complétées par ADMIN01, BACKUP01 et SIEM01 pour
  traiter les risques de la mission~1, par SUPERVISION01 pour la
  disponibilité, par PORTAIL01 et NEXTCLOUD01 pour l'accès distant des
  commerciaux, et par IA01 pour l'assistant (voir le tableau du contexte).
- *Accès distant* : les commerciaux itinérants consultent leurs fichiers par
  Nextcloud, derrière un portail en DMZ, seule entrée ouverte depuis
  l'extérieur (#section(<m2-portail>)). Un VPN reste hors périmètre.


// ------------------------------------------------------------------
== Zones de confiance et segmentation <m2-zones>
// ------------------------------------------------------------------
// Colonnes : Zone | VLAN | Réseau | Contenu | Confiance | Justification
#tableau(
  (auto, auto, auto, 1fr, auto, 1.2fr),
  ([Zone], [VLAN], [Réseau], [Contenu], [Confiance],
   [Pourquoi une zone à part]),
  centre: (1,),
  taille: petit,
  marge: 4pt,

  [WAN],        [—],  [DHCP école],
  [Réseau scolaire, Internet],
  [*Nulle*],
  [Réseau externe imposé, non maîtrisé],

  [POSTES],     [30], [`10.50.30.0/24`],
  [CLIENT01 (représente les postes des bureaux et du chai)],
  [*Faible*],
  [Point d'entrée le plus probable (phishing, R1, R3) : on le considère
   comme potentiellement compromis],

  [SERVEURS],   [20], [`10.50.20.0/24`],
  [DC01 (Samba AD), FS01 (Samba), SIEM01 (Wazuh), SUPERVISION01 (Zabbix), IA01 (assistant), tous sous Debian],
  [*Élevée*],
  [Contient l'annuaire et les données sensibles ; accès strictement
   limités aux flux nécessaires],

  [ADMIN],      [10], [`10.50.10.0/24`],
  [ADMIN01 (Debian), interfaces de gestion (OVS)],
  [*Très élevée*],
  [Seule zone autorisée à administrer (SSH vers les serveurs et FW01), ce
   qui protège contre R2 et R5],

  [SAUVEGARDE], [40], [`10.50.40.0/24`],
  [BACKUP01 (Debian)],
  [*Isolée*],
  [Les sauvegardes ne doivent pas être joignables depuis la production
   (R6, ransomware)],

  [DMZ],        [60], [`10.50.60.0/24`],
  [PORTAIL01 (nginx), NEXTCLOUD01 (Nextcloud), sous Debian],
  [*Faible*],
  [Seule zone joignable depuis le WAN, par PORTAIL01 : NEXTCLOUD01 n'atteint que
   l'annuaire et les fichiers, PORTAIL01 ni l'un ni l'autre (R16)],
)

Principe : *par défaut tout est interdit* entre zones. Seuls les flux de la
matrice (#section(<m2-flux>)) sont ouverts.


// ------------------------------------------------------------------
== Schéma logique
// ------------------------------------------------------------------
// Placement en coordonnées fixes (en cm) :
//   - colonne centrale x = 0 : réseau externe, FW01, Open vSwitch ;
//   - une zone par colonne, centrée en x = -6.5, -3.25, 0, 3.25, 6.5, de 3,1 cm de large ;
//   - le bus d'OVS (y = -5.3) passe au-dessus des cadres des zones (y = -6).
// En export HTML, Typst rend un schéma CeTZ en SVG via html.frame
#let schema-cetz(corps) = context if target() == "html" {
  html.frame({
    set text(font: "Source Sans 3", size: petit)
    show raw: set text(font: "Source Code Pro")
    corps
  })
} else {
  set text(size: petit)
  corps
}

#figure(
  schema-cetz(
    cetz.canvas({
      import cetz.draw: *

      // --- Réseau externe, pare-feu et commutateur ----------------
      boite(0,  0, 5, 1, fond: fond-externe)[
        Réseau scolaire / Internet \ #text(size: tres-petit)[(non fiable)]]
      boite(0, -2, 5, 1, fond: fond-parefeu)[
        *FW01* \ #text(size: tres-petit)[pare-feu / routeur (Debian, nftables)]]
      boite(0, -4, 5, 1, fond: fond-commutateur)[
        *Open vSwitch* \ #text(size: tres-petit)[(VM Debian 13)]]

      line((0, -0.5), (0, -1.5), stroke: 0.8pt)
      content((0.1, -1), anchor: "west",
        text(size: tres-petit)[WAN (DHCP école)])

      // Trunk : trait double entre FW01 et OVS
      line((-0.035, -2.5), (-0.035, -3.5), stroke: 0.6pt)
      line(( 0.035, -2.5), ( 0.035, -3.5), stroke: 0.6pt)
      content((0.15, -3), anchor: "west", text(size: tres-petit)[
        trunk 802.1Q : VLAN 10, 20, 30, 40, 60 \
        passerelle .1 dans chaque VLAN])

      // --- Cadres et titres des zones -----------------------------
      for (x, zone, titre) in (
        (-6.5, zone-admin,     [*VLAN 10* \ *ADMIN* \ `10.50.10.0/24`]),
        (-3.25, zone-serveur, [*VLAN 20* \ *SERVEURS* \ `10.50.20.0/24`]),
        ( 0, zone-poste,     [*VLAN 30* \ *POSTES* \ `10.50.30.0/24`]),
        ( 3.25, zone-sauve,  [*VLAN 40* \ *SAUVEGARDE* \ `10.50.40.0/24`]),
        ( 6.5, zone-dmz,     [*VLAN 60* \ *DMZ* \ `10.50.60.0/24`]),
      ) {
        cadre-zone(x - 1.52, -6, x + 1.52, -14.6, zone)
        content((x, -6.1), anchor: "north",
          text(size: tres-petit, align(center, titre)))
      }

      // --- Machines -----------------------------------------------
      let detail(corps) = text(size: tres-petit, corps)
      boite(-6.5,  -8.1, 2.75, 1)[ADMIN01 \ #detail[Debian, .10]]
      boite(-3.25,  -8.1, 2.75, 1)[DC01 \ #detail[Samba AD + DNS, .10]]
      boite(-3.25,  -9.5, 2.75, 1)[FS01 \ #detail[fichiers Samba, .20]]
      boite(-3.25, -10.9, 2.75, 1)[SIEM01 \ #detail[Wazuh, Debian, .30]]
      boite(-3.25, -12.3, 2.75, 1)[SUPERVISION01 \ #detail[Zabbix, Debian, .40]]
      boite(-3.25, -13.7, 2.75, 1)[IA01 \ #detail[assistant, Debian, .50]]
      boite( 0,  -8.1, 2.75, 1)[CLIENT01 \ #detail[Ubuntu, DHCP]]
      boite( 3.25,  -8.1, 2.75, 1)[BACKUP01 \ #detail[Debian, .10]]
      boite( 6.5,  -8.1, 2.75, 1)[PORTAIL01 \ #detail[nginx, .10]]
      boite( 6.5,  -9.5, 2.75, 1)[NEXTCLOUD01 \ #detail[Nextcloud, .20]]

      // --- Bus OVS vers le haut de chaque zone --------------------
      line((0, -4.5), (0, -5.3), stroke: 0.8pt)
      line((-6.5, -5.3), (6.5, -5.3), stroke: 0.8pt)
      for x in (-6.5, -3.25, 0, 3.25, 6.5) {
        line((x, -5.3), (x, -6), stroke: 0.8pt)
      }
    })
  ),
  caption: [Schéma logique de l'infrastructure de Vino Veritas],
) <m2-schema>


// ------------------------------------------------------------------
== Interconnexion hyperviseur, Open vSwitch et FW01
// ------------------------------------------------------------------
=== Choix de l'hôte <m2-hote>

Le sujet prévoit VMware Workstation. Mon poste étant un Mac ARM, la maquette
tourne sur une VM Google Cloud (x86) en virtualisation imbriquée. Comme l'hyperviseur
VMware du sujet, cet hôte porte la maquette mais n'est pas un actif de Vino
Veritas.

#tableau(
  (auto, 1fr),
  ([Élément], [Valeur]),

  [Fournisseur], [Google Cloud (Compute Engine), région `europe-west9` (Paris)],
  [Machine],     [`n2-highmem-8` : 8 vCPU (Intel), 64 Go de mémoire, disque 250 Go (`pd-balanced`)],
  [Système],     [Debian 13, QEMU/KVM, libvirt et Cockpit ; virtualisation imbriquée activée],
  [Accès],       [Aucune adresse publique ; sortie par Cloud NAT ; SSH par IAP uniquement ; Cockpit par tunnel SSH],
)

*Atouts* : 64~Go de RAM pour faire tourner les douze VM simultanément
(environ 42~Go), rien d'exposé sur Internet, indépendance vis-à-vis du réseau de
l'école, hébergement en UE et reconstruction à l'identique par IaC
(#section(<ctx-iac>)). *Limites* : surcoût de la virtualisation imbriquée
(surtout pour le bureau graphique de CLIENT01), arrêt hors séances (collecte SIEM démontrée
maquette allumée), latence du tunnel IAP sur les consoles (sans effet sur
les tests internes) et disque unique.

La conformité de l'hôte (KVM, libvirt, image de base et Cockpit) est
vérifiée par `mise run proof host` (#ref(<preuve-hote>),
#section(<annexe-preuves>)).

#capture("m2-01-cockpit-hote.png", [L'hôte dans Cockpit : machine Compute
  Engine, 8 vCPU, 63 Gio de mémoire])
#capture("m2-02-couts-gcp.png", [Coût estimé de la maquette en décembre 2026, aux
  prix publics hors taxes : 0,595~€ par heure allumée, 0,035~€ par heure éteinte])

=== Équivalence avec VMware <m2-cablage>

Sur KVM/libvirt, le principe est identique à VMware : chaque réseau libvirt
isolé (pont sans adresse, sans DHCP ni sortie) joue le rôle d'un « LAN
Segment », et le réseau `nat` celui du réseau de l'école. OVS tourne dans
une VM Debian~13 dédiée (`openvswitch-switch`), reliée à chaque VM par un
segment portant le même nom que son port OVS, et à FW01 par un unique
lien trunk (VLAN 10, 20, 30, 40, 60). Seul FW01 porte les cinq interfaces
VLAN (`admin`, `serveurs`, `postes`, `sauvegarde`, `dmz`, créées par cloud-init) ;
les autres VM n'ont aucun réglage VLAN à faire.

#tableau(
  (auto, auto, 1fr, auto, auto, auto),
  ([VM], [Carte], [Réseau libvirt], [Port OVS], [Mode], [VLAN]),
  taille: petit,

  [FW01],     [`wan` (virtio)],       [`nat` (réseau école)],   [—],            [—],     [—],
  [FW01],     [`trunk` (virtio)],     [Segment `seg-trunk`],    [`seg-trunk`],  [Trunk], [10, 20, 30, 40, 60],
  [ADMIN01],  [virtio],               [Segment `seg-admin`],    [`seg-admin`],  [Accès], [10],
  [DC01],     [virtio],               [Segment `seg-dc`],       [`seg-dc`],     [Accès], [20],
  [FS01],     [virtio],               [Segment `seg-fs`],       [`seg-fs`],     [Accès], [20],
  [CLIENT01], [virtio],               [Segment `seg-cli`],      [`seg-cli`],    [Accès], [30],
  [BACKUP01], [virtio (prévu)],       [Segment `seg-backup`],   [`seg-backup`], [Accès], [40],
  [PORTAIL01], [virtio],              [Segment `seg-portail`],  [`seg-portail`], [Accès], [60],
  [NEXTCLOUD01], [virtio],            [Segment `seg-nextcloud`], [`seg-nextcloud`], [Accès], [60],
  [SIEM01],   [virtio],               [Segment `seg-siem`],     [`seg-siem`],   [Accès], [20],
  [SUPERVISION01], [virtio],           [Segment `seg-supervision`], [`seg-supervision`], [Accès], [20],
  [IA01],     [virtio],               [Segment `seg-ia`],       [`seg-ia`],     [Accès], [20],
  [OVS],      [interface interne `mgmt`], [—],                  [interne],      [Accès], [10],
)


// ------------------------------------------------------------------
== Plan d'adressage IP <m2-ip>
// ------------------------------------------------------------------
// Colonnes : Machine | Rôle | VLAN | Adresse IP | Masque | Passerelle | DNS
#tableau(
  (auto, 1fr, auto, 2.4cm, auto, auto, 2.1cm),
  ([Machine], [Rôle], [VLAN], [Adresse IP], [Masque], [Passerelle], [DNS]),
  centre: (2, 4),
  taille: petit,
  marge: 4pt,

  [FW01 (WAN)],        [Sortie vers l'école],      [—],
  [DHCP école],        [—],   [DHCP école],      [DHCP école],

  [FW01 (VLAN 10)],    [Passerelle ADMIN],         [10],
  [`10.50.10.1`],      [/24], [—],               [—],

  [FW01 (VLAN 20)],    [Passerelle SERVEURS],      [20],
  [`10.50.20.1`],      [/24], [—],               [—],

  [FW01 (VLAN 30)],    [Passerelle POSTES + DHCP], [30],
  [`10.50.30.1`],      [/24], [—],               [—],

  [FW01 (VLAN 40)],    [Passerelle SAUVEGARDE],    [40],
  [`10.50.40.1`],      [/24], [—],               [—],

  [FW01 (VLAN 60)],    [Passerelle DMZ],           [60],
  [`10.50.60.1`],      [/24], [—],               [—],

  [OVS (gestion)],     [Commutateur virtuel],      [10],
  [`10.50.10.2`],      [/24], [`10.50.10.1`],    [`10.50.10.1` (FW01)],

  [ADMIN01],           [Poste d'administration (Debian, hors domaine)], [10],
  [`10.50.10.10`],     [/24], [`10.50.10.1`],    [`10.50.20.10`],

  [DC01],              [Samba AD + DNS],           [20],
  [`10.50.20.10`],     [/24], [`10.50.20.1`],    [`127.0.0.1`],

  [FS01],              [Serveur de fichiers (Samba)], [20],
  [`10.50.20.20`],     [/24], [`10.50.20.1`],    [`10.50.20.10`],

  [SIEM01],            [SIEM Wazuh (Debian, hors domaine)], [20],
  [`10.50.20.30`],     [/24], [`10.50.20.1`],    [`10.50.20.10`],

  [SUPERVISION01],     [Supervision Zabbix (Debian, hors domaine)], [20],
  [`10.50.20.40`],     [/24], [`10.50.20.1`],    [`10.50.20.10`],

  [IA01],              [Assistant local (Debian, hors domaine)], [20],
  [`10.50.20.50`],     [/24], [`10.50.20.1`],    [`10.50.20.10`],

  [CLIENT01],          [Poste utilisateur (Ubuntu)], [30],
  [DHCP, plage `.100`–`.199` (réservé : `.100`)],
                       [/24], [`10.50.30.1`],    [`10.50.20.10`],

  [BACKUP01],          [Serveur de sauvegarde (Debian, hors domaine)], [40],
  [`10.50.40.10`],     [/24], [`10.50.40.1`],    [`10.50.40.1` (FW01)],

  [PORTAIL01],         [Portail d'accès distant (Debian, hors domaine)], [60],
  [`10.50.60.10`],     [/24], [`10.50.60.1`],    [`10.50.60.1` (FW01)],

  [NEXTCLOUD01],       [Fichiers à distance (Debian, hors domaine)], [60],
  [`10.50.60.20`],     [/24], [`10.50.60.1`],    [`10.50.60.1` (FW01)],
)

Les machines d'infrastructure et ADMIN01 ont une adresse fixe (règles
ciblées comme F22, corrélation SIEM, fonctionnement même sans DHCP).
Les postes utilisateurs prennent une adresse dans la plage DHCP : les règles
visent la zone POSTES dans son ensemble. Seul CLIENT01 a une réservation
(`10.50.30.100`), pour qu'Ansible sache le joindre avant qu'il soit inscrit
dans le DNS du domaine ; aucune règle ne vise cette adresse.


// ------------------------------------------------------------------
== Matrice des flux minimaux <m2-flux>
// ------------------------------------------------------------------
Seuls les flux autorisés (`F1`–`F38`, `F5` supprimé) sont ouverts ; *tout le reste
est refusé et journalisé* (dont les 9 interdictions majeures `X1`–`X9`). Les
*règles temporaires* (`F21`, `F22`, GitHub dans `F18`) restent désactivées
hors intervention. `F14`, `F27` et `F31` restent dans un même VLAN : ils ne traversent
pas FW01 et relèvent du pare-feu local de la machine jointe.

- *Postes → Services internes (`F1`–`F7`, `F16`)* : AD (LDAP, Kerberos,
  SYSVOL), DNS et NTP vers DC01, SMB vers FS01 et DHCP sur FW01 ; `F5` (RPC)
  est supprimé, inutile pour des postes Linux ; aucun accès direct aux
  ports d'administration (`X3`), à la zone ADMIN (`X4`) ni aux sauvegardes
  (`X7`).
- *Sorties Internet encadrées (`F8`, `F9`, `F10`, `F17`–`F20`)* : web
  (80/443) pour les postes sans DNS externe (`X5`), HTTPS 443 uniquement
  pour les mises à jour des serveurs (`X6`), miroirs Debian et GitHub pour
  BACKUP01,
  liste blanche `SORTIE_ADMIN` pour ADMIN. Aucune entrée depuis le WAN
  (`X1`, `X2`), sauf le portail (`F30`).
- *Administration, sauvegarde et SIEM (`F11`–`F15`, `F21`–`F26`)* :
  administration en SSH exclusivement depuis ADMIN (`F11`–`F14`),
  sauvegarde initiée en mode « pull » par BACKUP01 (`F15`), remontée des
  agents Wazuh et syslog vers SIEM01 (`F23`–`F26`), aucun flux initié des
  serveurs vers les postes (`X8`).
- *Entre serveurs (`F27`)* : RPC de FS01 vers DC01, ouvert à FS01 seul dans
  le pare-feu local de DC01. FS01, membre du domaine par winbind, en a
  besoin, contrairement aux postes (`F5` supprimé).
- *Supervision (`F28`, `F29`)* : les agents Zabbix contactent SUPERVISION01,
  jamais l'inverse ; console réservée à la zone ADMIN.
- *DMZ (`F30`–`F37`)* : HTTPS du WAN vers PORTAIL01 (`F30`), puis de PORTAIL01
  vers NEXTCLOUD01 (`F31`). NEXTCLOUD01 joint l'annuaire en LDAPS (`F32`) et
  les partages de FS01 (`F33`). Les deux machines ont leurs mises à jour
  (`F34`), le DNS et l'heure de FW01 (`F35`), l'administration depuis ADMIN
  (`F36`) et leurs agents (`F28`, `F37`). Rien d'autre ne sort de la DMZ vers
  l'intérieur (`X9`).
- *Assistant (`F38`)* : HTTPS des postes vers IA01. Ses échanges avec DC01 et
  FS01 restent dans le VLAN~20.

Voir la #link(<tab-flux-ouverts>)[matrice des flux autorisés (`F1`–`F38`)]
et le #link(<tab-flux-refuses>)[tableau des 9 flux refusés (`X1`–`X9`)] en
#section(<annexe-flux>). Les deux schémas ci-dessous en donnent la vue
d'ensemble (vert : permanents ; orange pointillé : temporaires ; rouge :
refusés).

#figure(
  schema-cetz(
    cetz.canvas({
      decor-flux()

      // --- Vers FW01 et Internet -----------------------------------
      fleche((0, 3.2), (0, 4.2))
      etiquette((0.1, 3.7))[F20 (443, DNS, NTP)]

      // --- DMZ : tout passe par FW01, sauf F31 ---------------------
      fleche((-1.2, 4.2), (-1.2, 3.2))
      etiquette((-1.3, 3.7), ancre: "east")[F30 (443)]
      fleche((2.1, 3.0), (4.9, 3.0))
      etiquette((3.5, 3.05), ancre: "south")[F30, F36]
      fleche((4.9, 2.6), (2.1, 2.6))
      etiquette((3.5, 2.55), ancre: "north")[F28, F32–F35, \ F37]
      fleche((6.0, 3.05), (6.0, 2.8))
      etiquette((6.1, 2.93))[F31]

      // Bus au-dessus des zones ; F9, F10, F26 et F28 partagent la ligne
      // des SERVEURS (double flèche)
      cetz.draw.line((-7.2, 1.5), (5.4, 1.5), stroke: ouvert)
      fleche((0, 1.5), (0, 2.4))
      fleche((-7.2, 0), (-7.2, 1.5))
      etiquette((-7.1, 0.75))[F13, F19 : FW01 \ F18 : Internet \ F36 : DMZ]
      fleche((-3.0, 0), (-3.0, 1.5), double: true)
      etiquette((-2.9, 0.75))[
        F9 : FW01 \ F10 : Internet \ F26, F28 : journaux, mesures]
      fleche((1.2, 0), (1.2, 1.5))
      etiquette((1.3, 0.75))[F16 : FW01 \ F8 : Internet]
      fleche((5.4, 0), (5.4, 1.5))
      etiquette((5.5, 0.75))[F19 : FW01 \ F17 : Internet]

      // --- Entre zones voisines et dans une zone -------------------
      fleche((-6.3, -1.85), (-6.3, -3.25))
      etiquette((-6.2, -2.55))[F14]
      fleche((-4.9, -2.2), (-3.5, -2.2))
      etiquette((-4.2, -2.15), ancre: "south")[F11, F12 \ F25, F28, F29]
      fleche((0.7, -2.2), (-0.7, -2.2))
      etiquette((0, -2.15), ancre: "south")[F1–F4, F6, F7 \ F23, F28, F38]

      // --- Entre zones éloignées (sous les cadres) -----------------
      fleche((6.0, -4.4), (6.0, -5.0), (-1.6, -5.0), (-1.6, -4.4))
      etiquette((4.1, -4.95), ancre: "south")[F15, F24, F28]
      fleche((-6.0, -4.4), (-6.0, -5.6), (1.6, -5.6), (1.6, -4.4),
        style: temporaire)
      etiquette((-2.2, -5.65), ancre: "north")[F21 (temporaire)]
      fleche((-6.9, -4.4), (-6.9, -6.3), (6.9, -6.3), (6.9, -4.4),
        style: temporaire)
      etiquette((0, -6.35), ancre: "north")[F22 (temporaire)]
    })
  ),
  caption: [Flux ouverts entre les zones (vert : permanents ; orange :
    temporaires)],
) <m2-flux-ouverts>

#figure(
  schema-cetz(
    cetz.canvas({
      decor-flux(avec-ovs: false)

      // --- Aucune entrée depuis Internet ---------------------------
      fleche((0, 4.2), (0, 3.2), style: interdit)
      croix(0, 3.55)
      etiquette((0.38, 3.7))[
        X1, X2 : aucune entrée (sauf F30), \ pas d'administration du pare-feu]

      // --- De la DMZ vers l'intérieur ------------------------------
      fleche((4.9, 2.6), (2.1, 2.6), style: interdit)
      croix(2.3, 2.6)
      etiquette((3.6, 2.5), ancre: "north")[X9 : tout sauf F28, \ F32, F33 et F37]

      // --- Sorties vers Internet bloquées par FW01 -----------------
      fleche((-3.0, 0), (-3.0, 1.5), style: interdit)
      croix(-3.0, 1.7)
      etiquette((-2.9, 0.75))[X6 : tout sauf 443]
      fleche((1.2, 0), (1.2, 1.5), style: interdit)
      croix(1.2, 1.7)
      etiquette((1.3, 0.75))[X5 : DNS externe]

      // --- Entre zones voisines ------------------------------------
      fleche((0.7, -1.9), (-0.7, -1.9), style: interdit)
      croix(-0.7, -1.9)
      etiquette((0, -1.85), ancre: "south")[X3 : SSH]
      fleche((-0.7, -3.1), (0.7, -3.1), style: interdit)
      croix(0.7, -3.1)
      etiquette((0, -3.15), ancre: "north")[X8 : tout]
      fleche((3.5, -2.2), (4.9, -2.2), style: interdit)
      croix(4.9, -2.2)
      etiquette((4.2, -2.15), ancre: "south")[X7 : tout]

      // --- Entre zones éloignées (sous les cadres) -----------------
      fleche((1.6, -4.4), (1.6, -5.0), (-6.0, -5.0), (-6.0, -4.4),
        style: interdit)
      croix(-6.0, -4.4)
      etiquette((-3.72, -4.95), ancre: "south")[X4 : tout]
      fleche((-1.6, -4.4), (-1.6, -5.8), (6.0, -5.8), (6.0, -4.4),
        style: interdit)
      croix(6.0, -4.4)
      etiquette((2.2, -5.85), ancre: "north")[X7 : tout]
    })
  ),
  caption: [Flux explicitement refusés (X1 à X9)],
) <m2-flux-refuses>


// ------------------------------------------------------------------
== Justification de la segmentation (lien avec la mission~1) <m2-justification>
// ------------------------------------------------------------------
#tableau(
  (3.8cm, 2.2cm, 1fr),
  ([Choix], [Risques traités], [Explication]),
  taille: petit,

  [Postes séparés des serveurs], [R1, R2],
  [Un poste compromis ne voit des serveurs que les ports AD et SMB],

  [Zone ADMIN dédiée], [R2, R5],
  [Administration réservée à ADMIN01 (Debian hors domaine) : un vol
   d'identifiants sur un poste ne suffit pas],

  [Zone SAUVEGARDE isolée, en « pull »], [R6],
  [BACKUP01 (Debian hors domaine) vient chercher les données : invisible
   depuis la production, même avec un compte admin AD],

  [DNS imposé via DC01], [R7],
  [Bloque l'exfiltration par DNS externe et centralise la journalisation],

  [Sorties Internet restreintes par zone], [R7],
  [Les serveurs sortent uniquement sur 443 pour leurs mises à jour],

  [Une seule redirection depuis le WAN, vers une DMZ], [Sujet, R2, R15, R16],
  [Seul le portail est exposé, dans une zone qui n'atteint que deux services
   internes],

  [Refus par défaut + journalisation], [R7],
  [Tout flux imprévu est bloqué et journalisé],

  [SIEM01 en zone SERVEURS, console sur ADMIN], [R7, R12],
  [Copie des journaux hors des machines surveillées ; console réservée à
   ADMIN01],
)


// ------------------------------------------------------------------
== Limites, risques résiduels et évolutions <m2-limites>
// ------------------------------------------------------------------
Les risques résiduels globaux (DC unique, FW01 sans redondance R10,
exfiltration HTTPS R7) sont traités en #section(<m1-residuels>). Ce tableau
liste les limites propres à l'architecture réseau :

#tableau(
  (4.2cm, 4.8cm, 1fr),
  ([Limite], [Conséquence], [Compensation ou piste]),
  taille: petit,
  marge: 4pt,

  [Trafic interne à un VLAN non filtré par FW01 (DC01 ↔ FS01, poste ↔
   poste)],
  [Une machine compromise joint ses voisines sans passer par le pare-feu],
  [Pare-feu local sur chaque machine (nftables sur les serveurs, `ufw` sur
   les postes) ; piste : filtrage dans OVS ou isolation entre postes],

  [SIEM01 dans le même VLAN que DC01 et FS01],
  [Échanges internes non filtrés par FW01 ; machine unique gourmande
   (4 à 8~Go)],
  [Pare-feu local nftables sur SIEM01 (ports agent, console/SSH depuis
   ADMIN01) ; absence de redondance acceptée pour le TP],

  [Consoles AD et GPO de Windows indisponibles],
  [Pas d'édition de GPO : Samba les stocke, mais il faut les outils
   Windows pour les écrire],
  [Gestion AD par `samba-tool` en SSH sur DC01 et par Ansible ; réglages
   des postes posés par Ansible (piste : ADSys sur Ubuntu)],

  [Bureaux et chai dans le même VLAN POSTES],
  [Un poste compromis au chai voit ceux des bureaux],
  [Piste : VLAN dédié à la logistique],

  [Règles temporaires (F21, F22, GitHub)],
  [Risque d'oubli de désactivation après intervention],
  [Règles temporaires absentes par défaut du jeu de règles de FW01 :
   `mise run firewall:close` les retire toutes ; revue des règles chargées],

  [Période critique (novembre-décembre)],
  [Une erreur de règle bloquerait l'activité au pire moment],
  [Gel des changements majeurs du pare-feu et de l'adressage sur cette période],
)


// ------------------------------------------------------------------
== Accès distant des commerciaux itinérants <m2-portail>
// ------------------------------------------------------------------
Les commerciaux en tournée ont besoin de *consulter* leurs dossiers et les
factures de leurs clients, depuis un navigateur ou l'application mobile de
*Nextcloud*. Deux machines s'en chargent, dans une DMZ : PORTAIL01 reçoit les
connexions, NEXTCLOUD01 montre les fichiers.

#tableau(
  (auto, 1fr),
  ([Élément], [Choix]),

  [Zone],             [*DMZ* (VLAN~60, `10.50.60.0/24`)],
  [Entrée],           [Port 443 du WAN de FW01, redirigé vers PORTAIL01 (F30), qui ralentit les
                       essais de mot de passe et transmet à NEXTCLOUD01 (F31)],
  [Authentification], [Mot de passe du domaine, puis code à usage unique
                       (#section(<m4-mfa>))],
  [Droits],           [Service Commercial seulement ; partages #partage("Commercial"),
                       #partage("FacturesClients") et #partage("Commun"), *en lecture seule*],
  [Fichiers],         [Ils restent sur FS01, ouverts avec le compte du
                       visiteur : mêmes droits et même journal qu'au bureau],
)

*Pourquoi pas un VPN ?* WireGuard sur FW01, d'abord envisagé, donnerait au
portable un accès réseau, donc un point d'entrée de plus si ce portable est
infecté, et ne gère pas lui-même de second facteur. Nextcloud ne donne accès
qu'à des fichiers. Le VLAN~50 reste réservé à un VPN si un autre besoin
apparaît.

*Dans la maquette*, le WAN de FW01 est le réseau `nat` privé de l'hôte : le
portail n'est pas exposé sur Internet. Le certificat est autosigné ; en
production, il faudrait un nom public et un certificat reconnu.

*Limites :*
- l'application mobile n'envoie qu'un jeton : Nextcloud garde donc le mot de
  passe du domaine, chiffré, pour ouvrir FS01. NEXTCLOUD01 compromis, les
  comptes qui s'y sont connectés le seraient aussi, avec leurs droits du
  bureau : la lecture seule est appliquée par Nextcloud, pas par FS01 ;
- trois mots de passe faux saisis de l'extérieur verrouillent le compte
  15~minutes, au bureau aussi (le seuil est de cinq, mais Nextcloud présente
  chaque mot de passe deux fois à DC01) : quelqu'un peut donc gêner un
  commercial ;
- Nextcloud n'est pas un paquet Debian : ses mises à jour se font à la main,
  en changeant la version dans le code.
