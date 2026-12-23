// ==================================================================
// Synthèse : une page pour la direction, puis où trouver chaque livrable
// L'avancement est calculé à partir de data/*.yaml (tracabilite.typ).
// ==================================================================
#import "../macros.typ": *
#import "../tracabilite.typ": *

#heading(numbering: none)[Synthèse]

*Objet.* Vino Veritas, négociant en vins à Bordeaux (30 collaborateurs,
site unique), sort d'un audit défavorable : comptes partagés, utilisateurs
administrateurs de leur poste, NAS lisible par tous, sauvegarde jamais
testée. Ce rapport conçoit, déploie, teste et documente une infrastructure
sécurisée qui y répond, à partir d'une analyse de risques. Le sujet prévoit
pfSense et Windows ; la maquette utilise des équivalents libres (pare-feu
Debian, domaine Active Directory servi par Samba, poste Ubuntu), voir
#section(<ctx-ecart>).

*Enjeux.* Disponibilité en novembre-décembre, confidentialité du fichier
clients, des tarifs et des données RH, intégrité des RIB fournisseurs.

*Choix principaux.*
- *Segmentation* en cinq zones (ADMIN, SERVEURS, POSTES, SAUVEGARDE, DMZ)
  derrière le pare-feu FW01, avec une matrice de flux minimaux : tout ce qui n'est
  pas autorisé est refusé (#section(<m2-zones>), #section(<m2-flux>)).
- *Sept machines ajoutées* pour traiter des risques, la disponibilité et
  l'accès distant :
  un poste d'administration dédié (ADMIN01), un serveur de sauvegarde hors
  domaine (BACKUP01), un SIEM (SIEM01), un serveur de supervision
  (SUPERVISION01), l'accès distant (PORTAIL01 et NEXTCLOUD01) et un assistant
  local (IA01).
- *Accès distant* : les commerciaux consultent leurs fichiers avec
  Nextcloud, isolé dans une DMZ, avec mot de passe et code à usage unique, en lecture seule
  (#section(<m2-portail>), #section(<m4-mfa>)).
- *Identités* : comptes nominatifs, comptes d'administration séparés des
  comptes de travail, administration depuis ADMIN01 seulement
  (#section(<m4>)).
- *Données* : un partage et un groupe d'accès par service sur FS01
  (#section(<m5-droits>)).
- *Disponibilité* : pouvoir reconstruire vite plutôt que rendre chaque
  serveur indestructible ; configuration décrite dans des scripts,
  données restaurées depuis BACKUP01 (#section(<m1-plan>)).

*Avancement des tests.* #avancement.reussis tests réussis sur
#avancement.tests ; #avancement.a-prouver faits dont la preuve reste à
joindre ; #avancement.echecs en échec. #avancement.mesures-validees mesures
sur #avancement.mesures sont vérifiées par au moins un test réussi
(#section(<m8-tracabilite>)).

#barre-avancement()

*Risques résiduels majeurs* (#section(<m1-residuels>)) : contrôleur de
domaine unique, FW01 et OVS sans redondance, ransomware et phishing
réduits mais pas éliminés, exfiltration encore possible par un utilisateur
légitime, fraude au RIB qui repose en partie sur une procédure humaine.

*Où trouver les livrables du sujet :*

#tableau(
  (1fr, 1.4fr),
  ([Livrable final], [Sections]),
  taille: petit,

  [Dossier d'architecture : schéma, plan IP, segmentation et inventaire],
  [Schéma (#ref(<m2-schema>)), plan IP (#section(<m2-ip>)), zones
   (#section(<m2-zones>)) et justification de la segmentation
   (#section(<m2-justification>)), inventaire des actifs et des données
   (#section(<m1-actifs>), détail en #section(<annexe-inventaires>))],

  [Analyse de risques et plan de traitement],
  [Matrice de risques (#section(<m1-matrice>)), plan de traitement
   (#section(<m1-plan>)), risques résiduels (#section(<m1-residuels>))],

  [Dossier de sécurisation : configurations, GPO, chiffrement, contrôle
   d'accès et justification],
  [Réseau (#section(<m3>)), Active Directory et stratégies (#section(<m4>)),
   serveur de fichiers et chiffrement (#section(<m5>)), poste client
   (#section(<m6>)), journalisation (#section(<m7>))],

  [Matrice des flux réseau et matrice des droits sur les fichiers],
  [Flux (#section(<m2-flux>)), règles nftables de FW01 (#section(<m3-filtrage>)),
   droits (#section(<m5-droits>))],

  [Cahier de recette avec résultats et preuves],
  [Cahier de recette (#section(<m8-recette>)), tests de chaque mission,
   matrice de traçabilité (#section(<m8-tracabilite>))],

  [Rapport d'audit final : écarts, risques résiduels et recommandations],
  [#section(<m8-audit>)],

  [Soutenance avec démonstration pratique],
  [Hors de ce document],
)
