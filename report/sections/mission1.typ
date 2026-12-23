// ==================================================================
// Mission 1 -- Analyse des besoins et des risques
// ==================================================================
#import "../macros.typ": *
#import "../tracabilite.typ": *

= Mission 1 -- Analyse des besoins et des risques


// ------------------------------------------------------------------
== Besoins de sécurité par service
// ------------------------------------------------------------------
#tableau(
  (auto, 1fr, 2.8cm, 1fr),
  ([Service], [Données manipulées], [Besoin principal], [Remarque]),
  taille: petit,

  [Direction],           [Stratégie, contrats, marges],
  [Confidentialité],     [Cible privilégiée (phishing ciblé)],

  [Ressources humaines], [Dossiers du personnel, salaires, arrêts maladie],
  [Confidentialité (RGPD)],
  [Données personnelles et parfois de santé],

  [Comptabilité],        [Factures, paie, RIB fournisseurs],
  [Intégrité et confidentialité],
  [Fraude au RIB ; compte partagé relevé par l'audit],

  [Informatique],        [Comptes admin, configurations, sauvegardes],
  [Intégrité et authentification],
  [Détient tous les accès d'administration],

  [Commercial],          [Fichier clients, tarifs négociés, commandes],
  [Confidentialité et disponibilité],
  [Exposés au phishing ; données convoitées par les concurrents ; bloqués
   en cas de panne],

  [Logistique],          [Commandes, stocks, planning des livraisons],
  [Disponibilité],
  [Bloqués en cas de panne, surtout en novembre-décembre],
)

Cinq exigences découlent de ces besoins : *cloisonnement* par service
(moindre privilège), *comptes nominatifs* (fin des comptes partagés),
*disponibilité* en novembre-décembre, *traçabilité* des accès sensibles et
*conformité RGPD* pour les dossiers RH.


// ------------------------------------------------------------------
== Synthèse des actifs, données et menaces <m1-actifs>
// ------------------------------------------------------------------
Plutôt que d'alourdir cette section, les trois inventaires complets
(`A1`–`A9`, `D1`–`D10`, `M1`–`M10`) figurent en #section(<annexe-inventaires>).
À retenir :

- *Actifs critiques (`A1`–`A9`)* (#link(<tab-actifs>)[voir le tableau complet]) : quatre actifs cumulent une cotation
  maximale (4/4) sur les critères clés — le contrôleur de domaine (`A1`), le
  serveur de fichiers qui remplace le NAS (`A2`), les comptes à privilèges
  (`A6`) et les sauvegardes (`A8`). Le pare-feu FW01 (`A4`), OVS (`A5`), les postes
  (`A3`), les comptes utilisateurs (`A7`) et les journaux (`A9`) complètent
  le périmètre.
- *Données les plus sensibles (`D1`–`D10`)* (#link(<tab-donnees>)[voir le tableau complet]) : dossiers RH / santé soumis au
  RGPD (`D1`), factures et RIB fournisseurs (`D2`), fichier clients et
  tarifs négociés (`D4`), ainsi que la base AD (`D6`) et les sauvegardes qui
  agrègent l'ensemble (`D10`).
- *Menaces retenues (`M1`–`M10`)* (#link(<tab-menaces>)[voir le tableau complet]) : dix scénarios regroupés en trois familles
  — *compromission poste/AD* (ransomware `M1`, vol d'identifiants `M2`,
  mouvements latéraux `M3`, supports USB `M8`), *fuite et fraude*
  (exfiltration `M4`, fraude au RIB `M7`), et *continuité / hygiène* (erreur
  humaine `M5`, indisponibilité `M6`, sinistre physique `M9`, failles non
  corrigées `M10`).


// ------------------------------------------------------------------
== Cartographie des risques <m1-matrice>
// ------------------------------------------------------------------
Chaque risque est évalué sur une échelle de 1 à 4 en *vraisemblance (V)*
(1 Rare à 4 Quasi certain) et en *impact (I)* (1 Mineur à 4 Critique,
#link(<tab-echelles>)[échelles détaillées]), *avant traitement* (situation
constatée par l'audit). Le niveau découle du produit $V times I$ : faible
(1–2), moyen (3–4), élevé (6–8), critique (9 et plus).

#carte-risques()

Sept risques ressortent en zone *critique* : le ransomware (`R1`), le rebond
latéral depuis un poste admin (`R2`), le vol d'identifiants partagés (`R3`),
le NAS ouvert à tous (`R4`), la perte simultanée des sauvegardes USB (`R6`),
les failles non corrigées (`R15`) et l'usage d'un compte volé depuis
l'extérieur (`R16`, ajouté avec l'accès distant des commerciaux). Voir la
#link(<tab-matrice-risques>)[matrice détaillée des 17 risques (`R1`–`R17`)]
en #section(<annexe-risques>).


// ------------------------------------------------------------------
== Plan de traitement priorisé <m1-plan>
// ------------------------------------------------------------------
*Principe retenu pour la disponibilité : pouvoir reconstruire vite.*
La configuration est décrite dans des scripts (OpenTofu / Ansible) et les
données sont restaurées depuis BACKUP01. Le
#link(<tab-plan-traitement>)[tableau complet des 17 mesures] est
en #section(<annexe-risques>) ; il s'organise en trois vagues, plus deux ajouts :

- *Vague 1 — Urgences d'audit (#link(<tab-plan-traitement>)[mesures P1 à P5])* : segmentation réseau + retrait des
  droits admin locaux (`R1`, `R2`), mot de passe local unique par machine, sauvegarde isolée en « pull »
  BACKUP01 (`R6`), comptes nominatifs et politique de mots de passe (`R3`),
  migration du NAS vers FS01 avec groupes AGDLP (`R4`).
- *Vague 2 — Défense en profondeur (#link(<tab-plan-traitement>)[mesures P6 à P10])* : mises à jour encadrées
  (`R15`), comptes d'administration dédiés `adm-` depuis ADMIN01 (`R5`),
  audit des fichiers sensibles et fraude au RIB (`R12`), restauration AD
  testée (`R8`), journalisation centralisée SIEM01 et filtrage sortant
  (`R7`).
- *Vague 3 — Continuité et acceptation (#link(<tab-plan-traitement>)[mesures P11 à P15])* : chiffrement au repos
  LUKS (`R11`), sauvegardes hors site (`R14`), clichés instantanés
  (`R9`), configuration réseau décrite en code (`R10`), et acceptation encadrée du
  risque USB (`R13`).
- *Ajout — Accès distant (#link(<tab-plan-traitement>)[mesure P16])* : Nextcloud en
  DMZ avec second facteur pour les commerciaux itinérants (`R16`), numéroté à
  la suite sans suivre l'ordre de priorité.
- *Ajout — Assistant (#link(<tab-plan-traitement>)[mesure P17])* : modèle de langue
  local, qui répond selon les droits de chacun (`R17`), numéroté de même.

*Correspondance avec l'audit :*

#tableau(
  (1fr, auto, 1fr, auto),
  ([Constat de l'audit], [Risque], [Mesure principale], [Priorité]),
  centre: (1, 3),
  taille: petit,

  [Compte et mot de passe partagés],    [R3, R12],
  [Comptes nominatifs, politique de mots de passe],               [4, 8],
  [Tous administrateurs de leur poste], [R1, R2],
  [Retrait des droits admin locaux, mot de passe / accès SSH unique par machine], [1, 2],
  [NAS lisible par tous],               [R4],
  [Migration vers FS01 avec un partage et un groupe par service], [5],
  [Sauvegarde USB jamais testée],       [R6],
  [BACKUP01, copie hors site, test de restauration],              [3],
)


// ------------------------------------------------------------------
== Risques résiduels et justification <m1-residuels>
// ------------------------------------------------------------------
Onze points résiduels ou hors périmètre sont assumés et compensés
(#link(<tab-residuels>)[tableau complet des risques résiduels] en
#section(<annexe-risques>)) :

- *Acceptés (contraintes de maquette/PME)* : DC unique (`R8`), FW01 et
  OVS sans redondance (`R10`), usage ponctuel de clés USB (`R13`) et
  sinistre physique (`R14`) — compensés par la reconstruction rapide via
  scripts et les sauvegardes hors site.
- *Réduits mais non éliminés* : phishing/ransomware (`R1`, `R3`), sécurité
  du dépôt de scripts et des fichiers de secrets hors Git, MFA absente à l'ouverture de session sur les postes,
  compte volé utilisé de l'extérieur (`R16`, phishing en temps réel),
  exfiltration par un utilisateur légitime en HTTPS (`R7`, compensée par
  alertes SIEM01) et fraude au RIB (`R12`, partiellement organisationnelle).
- *Hors périmètre* : sécurité des portables emportés hors des locaux et accès
  réseau complet par VPN. Les commerciaux itinérants passent par Nextcloud.
