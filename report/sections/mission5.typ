// ==================================================================
// Mission 5 -- Serveur de fichiers
//
// Questions encore ouvertes (à trancher avant le rendu) :
//   - valider la matrice des droits
//   - sous-dossier Comptabilite\Fournisseurs (R12)
//   - clichés instantanés : volume LVM ou Btrfs pour shadow_copy2 ?
//
// Captures à faire (pas encore d'emplacement dans le brouillon) :
//   - `testparm -s` sur FS01 et `getfacl` d'un partage
//   - appartenances d'un groupe DL_ (`samba-tool group listmembers`)
//   - exécution de files.yml (ok / changed) et de sa vérification
// ==================================================================
#import "../macros.typ": *
#import "@preview/cetz:0.5.3"
#import "mission2.typ": boite, cadre-zone, fleche, fond-parefeu, schema-cetz, zone-serveur
#import "../tracabilite.typ": *

= Mission 5 -- Serveur de fichiers <m5>


// ------------------------------------------------------------------
== Démarche
// ------------------------------------------------------------------
L'audit a trouvé un NAS lisible par tous (R4). Cette mission le remplace
par FS01, serveur Samba (Debian~13) membre du domaine :
+ un partage par service, dans un dossier racine réservé aux
  administrateurs ;
+ des groupes d'accès selon la méthode AGDLP ;
+ une matrice des droits appliquée deux fois : sur le partage et en ACL
  POSIX sur les dossiers ;
+ le chiffrement des échanges (SMB~3) et des données au repos
  (LUKS) ;
+ l'audit des accès aux fichiers sensibles ;
+ les clichés instantanés, la sauvegarde et un test de restauration.


// ------------------------------------------------------------------
== Arborescence
// ------------------------------------------------------------------
Tous les partages sont dans `/srv/partages` sur FS01, un volume de données
à part (#section(<m5-luks>)) : un partage plein ne sature pas le disque
système.

#tableau(
  (auto, auto, 1fr, auto),
  ([Partage], [Dossier], [Données (mission~1)], [Service propriétaire]),
  taille: petit,

  partage("Direction"),    [`/srv/partages/Direction`],
  [D3 — stratégie, contrats, marges],      [Direction],
  partage("RH"),           [`/srv/partages/RH`],
  [D1 — dossiers du personnel, salaires],  [RH],
  partage("Comptabilite"), [`/srv/partages/Comptabilite`],
  [D2 — factures, paie, RIB fournisseurs], [Comptabilité],
  partage("Informatique"), [`/srv/partages/Informatique`],
  [Documentation technique],               [Informatique],
  partage("Commercial"),   [`/srv/partages/Commercial`],
  [D4 — fichier clients, tarifs],          [Commercial],
  partage("Logistique"),   [`/srv/partages/Logistique`],
  [D5 — commandes, stocks, livraisons],    [Logistique],
  partage("FacturesClients"), [`/srv/partages/FacturesClients`],
  [Factures émises aux clients],           [Comptabilité],
  partage("Commun"),       [`/srv/partages/Commun`],
  [D7 — documents communs],                [Tous],
)

`/srv/partages` n'est pas partagé : il appartient à `root` et n'est
ouvert à personne d'autre que les groupes de chaque partage, qui n'ont que
le droit de le traverser. Aucun dossier de partage n'a de droit pour
« autres » (`o::---`) : un compte du domaine sans groupe ne lit rien.


// ------------------------------------------------------------------
== Groupes d'accès (AGDLP)
// ------------------------------------------------------------------
Les droits ne sont jamais donnés à un compte, mais à des groupes, en deux
étages :
- *groupe global par service* (`GG_`) : il regroupe les comptes du
  service. Il dit _qui est qui_ ;
- *groupe local de domaine par partage et par niveau* (`DL_`) : il reçoit
  les droits sur un partage, en lecture-écriture (`_RW`) ou en lecture
  seule (`_RO`). Il dit _qui a droit à quoi_.

Les groupes globaux sont membres des groupes locaux de domaine, qui
reçoivent les droits (Accounts → Global → Domain Local → Permissions).

#tableau(
  (1fr, 1fr),
  ([Groupes globaux], [Groupes locaux de domaine]),
  taille: petit,

  [`GG_Direction`, `GG_RH`, `GG_Comptabilite`, `GG_Informatique`,
   `GG_Commercial`, `GG_Logistique`],
  [`DL_<Partage>_RW` pour chaque partage ; `DL_<Partage>_RO` quand un autre
   service a besoin de lire],
)

Intérêt : un nouvel arrivant est ajouté à un seul groupe (celui de son
service) et reçoit tous ses droits. Donner à la Direction la lecture de la
Comptabilité se fait en ajoutant `GG_Direction` à `DL_Comptabilite_RO`,
sans toucher aux ACL. La matrice se lit directement dans les
appartenances des groupes `DL_`.

Les groupes sont créés sur DC01 par `samba-tool group add` (`--group-scope
Global` ou `Domain`) et rangés dans l'unité d'organisation `Groupes` du
domaine. FS01 les voit par winbind.
Les comptes, eux, sont dans une sous-OU par service
(`Utilisateurs > Comptabilite`…) et chacun est membre du `GG_` de son
service : voir la mission~4. Les OU ne donnent aucun droit sur les
fichiers ; seuls les groupes en donnent.

Les appartenances des groupes `DL_` sont appliquées en liste complète : le
rôle `ad_directory` ajoute les membres manquants et retire les autres. La
matrice reste la seule source, un ajout manuel est annulé au passage
suivant.


// ------------------------------------------------------------------
== Matrice des droits <m5-droits>
// ------------------------------------------------------------------
Chaque service dispose de son propre partage en lecture-écriture ; les accès
transverses restent limités au strict besoin métier (principe du moindre
privilège, mesure~5, `R4`). La Direction consulte la Comptabilité, le
Commercial et la Logistique en lecture seule : elle vérifie l'activité sans
pouvoir modifier accidentellement un RIB fournisseur (`R12`). Le partage RH
reste strictement réservé au service RH (RGPD, `D1`). Le groupe
`Domain Admins` conserve un accès d'administration en lecture-écriture sur
chaque partage.

#tableau(
  (auto, 1fr, 1fr, 1.1fr),
  ([Partage], [Lecture-écriture (`DL_*_RW`)], [Lecture seule (`DL_*_RO`)], [Justification]),
  taille: petit,

  partage("Direction"),    [`GG_Direction`],    [—],
  [Données stratégiques et marges (`D3`)],
  partage("RH"),           [`GG_RH`],           [—],
  [Données personnelles et santé, RGPD (`D1`)],
  partage("Comptabilite"), [`GG_Comptabilite`], [`GG_Direction`],
  [Écriture limitée au service face à la fraude au RIB (`D2`, `R12`)],
  partage("Informatique"), [`GG_Informatique`], [—],
  [Configurations et documentation technique],
  partage("Commercial"),   [`GG_Commercial`],   [`GG_Direction`],
  [Fichier clients et tarifs confidentiels (`D4`)],
  partage("Logistique"),   [`GG_Logistique`],   [`GG_Commercial`, `GG_Direction`],
  [Consultation des stocks et plannings de livraison (`D5`)],
  partage("FacturesClients"), [`GG_Comptabilite`], [`GG_Commercial`, `GG_Direction`],
  [Suivi des clients, sans ouvrir la paie ni les RIB de #partage("Comptabilite")],
  partage("Commun"),       [Tous les `GG_` (6 services)], [—],
  [Documents partagés non sensibles (`D7`)],
)

Cette matrice est déclarée une seule fois dans le dépôt
(#gh-fichier("infra/ansible/group_vars/all.yml")) : DC01 en déduit les
groupes `DL_` et FS01 les partages ainsi que les ACL POSIX.

// ------------------------------------------------------------------
== Droits de partage et ACL POSIX
// ------------------------------------------------------------------
Les droits sont posés à deux niveaux, et Samba applique le plus
restrictif des deux :

#tableau(
  (auto, 1fr),
  ([Niveau], [Contenu]),
  taille: petit,

  [Partage (`smb.conf`)],
  [`valid users` : les groupes `DL_` du partage et `Domain Admins` ;
   `write list` : `DL_*_RW` et `Domain Admins` ; `read list` : `DL_*_RO`.
   Pas d'accès invité ni anonyme],
  [Dossier (ACL POSIX)],
  [`group:DL_*_RW:rwx`, `group:DL_*_RO:r-x`, `group:Domain Admins:rwx`,
   rien pour « autres », recopiés en ACL par défaut pour que les nouveaux
   fichiers en héritent],
)

Les droits de partage reprennent la matrice plutôt que de laisser le
partage ouvert à tous : une erreur dans les ACL d'un sous-dossier ne
suffit pas à ouvrir le partage à un autre service.

*Énumération basée sur l'accès* (`access based share enum`) activée sur
chaque partage : un utilisateur ne voit que les partages qu'il peut ouvrir.
Un commercial qui parcourt `\\FS01` ne voit même pas le partage RH.


// ------------------------------------------------------------------
== Chiffrement en transit (SMB 3)
// ------------------------------------------------------------------
- *Chiffrement SMB exigé* (`server smb encrypt = required`) : les fichiers
  circulent chiffrés (AES) entre les postes et FS01, même si le flux F7
  passe par FW01 et OVS. Un client qui ne sait pas chiffrer est refusé.
- *SMB~1 refusé* (`server min protocol = SMB3`) : vieux protocole sans
  chiffrement, exploité par WannaCry (R1). Samba ne le propose plus par
  défaut ; le rôle fixe quand même le minimum, au cas où il serait changé.


// ------------------------------------------------------------------
== Traçabilité
// ------------------------------------------------------------------
Le module `full_audit` de Samba journalise, sur les partages RH,
Comptabilite, Commercial et FacturesClients, les connexions, ouvertures, créations,
renommages et suppressions, avec le compte et l'adresse du client
(échecs de connexion et d'ouverture compris). Les entrées vont dans
le journal système de FS01 (`syslog`), d'où l'agent Wazuh les envoie à
SIEM01 (mission~7) : une modification du fichier des RIB fournisseurs est
visible (R12).

#todo[règle d'alerte Wazuh sur `Comptabilite/Fournisseurs` (mission~7)]


// ------------------------------------------------------------------
== Consultation des droits (Cockpit)
// ------------------------------------------------------------------
Cockpit, sur FS01, offre à l'administrateur un navigateur de fichiers et
une page _Droits des partages_ : pour chaque utilisateur et chaque
partage, l'accès en vigueur et le groupe qui le donne. Elle lit la
configuration de Samba, les ACL à la racine des partages et les groupes
du domaine, et non la matrice d'Ansible : un droit accordé à tort
par un groupe s'y voit.

#capture("m5-01-cockpit-droits.png", [Droits des partages dans Cockpit,
  lus sur FS01])

Cockpit n'écoute que sur `127.0.0.1` ; on l'atteint par un tunnel SSH
depuis la zone ADMIN (F11), sans nouveau flux. *Limite* : il lit les
fichiers sans passer par Samba, donc hors du journal `full_audit`. Il est
réservé à l'administration ; les utilisateurs passent par SMB.


// ------------------------------------------------------------------
== Chiffrement au repos (LUKS) <m5-luks>
// ------------------------------------------------------------------
BitLocker n'existe pas sous Linux ; l'équivalent est LUKS, sur un volume
de données dédié aux partages.

`/srv/partages` est donc un volume LUKS2 (AES-XTS, clé de 512~bits) sur un
second disque de FS01 (mesure~13, R11). Deux clés l'ouvrent :
- *le TPM~2.0* de la machine, virtuel dans le labo : il déverrouille le
  volume au démarrage, sans saisie, comme BitLocker avec un TPM ;
- *une clé de secours* aléatoire, conservée hors du serveur et hors du
  dépôt Git, si le TPM est perdu ou remplacé.

Le disque volé seul est illisible. Samba attend le montage du volume pour
démarrer : si le déverrouillage échoue, les partages sont indisponibles,
mais aucun fichier n'est écrit en clair sur le disque système.

*Limites :*
- le chiffrement protège un disque volé ou mis au rebut, pas un serveur
  allumé : les droits et l'audit restent nécessaires ;
- le vol du serveur entier, TPM compris, n'est pas couvert : le volume
  s'ouvrirait au démarrage. Un code à saisir à chaque démarrage le
  couvrirait, mais bloquerait les partages après une coupure ;
- le chiffrement des sauvegardes, prévu par la même mesure, est assuré par
  BACKUP01 (#section(<m5-dispo>)).

Le test T8 redémarre FS01 à froid, puis contrôle le volume. Le remplacement
du TPM a aussi été essayé : TPM effacé, le volume reste fermé, puis Ansible
le rouvre avec la clé de secours et enrôle le nouveau TPM.


// ------------------------------------------------------------------
== Disponibilité et restauration <m5-dispo>
// ------------------------------------------------------------------
=== Sauvegarde par BACKUP01

L'audit a trouvé une seule sauvegarde, sur un disque USB toujours branché et
jamais testé (R6). BACKUP01 la remplace
(#gh-dossier("infra/10-backup"), mesure~3). Hors du domaine et seul dans sa
zone, il vient chercher les données (F15), et aucune machine ne peut le
joindre (X7) : un ransomware présent sur FS01 n'a pas de chemin vers les
sauvegardes.

Chaque nuit à 3~h, *restic* copie les partages de FS01 et les archives de
l'annuaire de DC01 :
- *en lecture seule* : un partage caché, `Sauvegarde$`, réservé au compte
  `svc-backup` et à l'adresse de BACKUP01, en SMB~3 chiffré ;
- *dans un dépôt chiffré* (mesure~13), dont la clé est aussi conservée hors
  de BACKUP01 et hors du dépôt Git ;
- *avec 7~sauvegardes quotidiennes, 4~hebdomadaires et 12~mensuelles* : un
  fichier supprimé (R9) ou un RIB modifié (R12) se retrouve même
  s'il est découvert tard ;
- *avec un contrôle du dépôt* à chaque passage. Si une source est absente ou
  vide, la sauvegarde est en échec et aucune ancienne n'est supprimée.

Une console web, *Backrest*, sert à parcourir les sauvegardes et à restaurer
un fichier. Elle n'écoute que sur BACKUP01, demande un mot de passe et
s'ouvre par un tunnel SSH depuis ADMIN01 (F22). Le système lui interdit
d'écrire dans le dépôt : même un compte volé sur cette console ne peut pas
supprimer de sauvegarde. Elle donne en revanche accès à leur contenu.

#capture("m5-02-backrest-tableau-de-bord.png", [Tableau de bord de Backrest : DC01
  et FS01 sauvegardés, configuration en lecture seule])
#capture("m5-backrest-fs01.png", [Console Backrest de BACKUP01 : sauvegarde de
  FS01 et règle de conservation])
#capture("m5-03-backrest-depot.png", [Dépôt restic `vinoveritas` : dernières
  sauvegardes de DC01 et de FS01])

Le test T10 supprime un fichier de FS01, le restaure et le remet en place
avec les droits de son partage. Il restaure aussi à part la dernière
sauvegarde complète.

*Limites :*
- les droits ne sont pas dans la sauvegarde : ils viennent de la matrice
  (#section(<m5-droits>)) et s'appliquent par héritage aux fichiers remis en
  place ;
- la clé se trouve aussi sur BACKUP01, qui s'en sert chaque nuit : le
  chiffrement protège le disque du dépôt et ses copies, pas le vol de la
  machine entière ;
- FS01 vérifie `svc-backup` auprès de DC01 : si DC01 est arrêté, FS01 n'est
  pas sauvegardé. Les sauvegardes existantes restent lisibles sans le
  domaine.

#todo[copie hors site (mesure~14), alerte en cas d'échec (agents Zabbix et Wazuh)]

=== Clichés instantanés et quotas

#todo[clichés instantanés (`shadow_copy2` sur un volume LVM ou Btrfs) et
quotas]


// ------------------------------------------------------------------
== Assistant local, selon les droits de chacun (IA01) <m5-assistant>
// ------------------------------------------------------------------
L'étape~12 (#gh-dossier("infra/12-ia")) ajoute *IA01* : une page où chacun pose
une question, et un petit modèle de langue (Ministral~3, 3~milliards de
paramètres) qui répond à partir des documents de l'entreprise, avec ses sources.
Le modèle tourne sur la machine : ni les documents ni les questions ne partent
chez un fournisseur.

*Le risque* : un assistant qui chercherait partout pour tout le monde donnerait
les salaires ou les RIB à qui les demande, malgré la matrice des droits (R17). On
ne peut pas compter sur le modèle pour garder un secret. Le tri se fait donc
*avant* lui : chaque partage a sa propre base de documents, ouverte aux seuls
groupes `GG_` qui peuvent lire ce partage. À chaque question, Open WebUI ne
cherche que dans les bases de la personne, et le modèle ne reçoit rien d'autre.

*Le principe est un RAG* (_retrieval-augmented generation_) : le modèle n'a pas
appris les documents ; on cherche d'abord les bons passages, puis on les lui donne
avec la question.

#figure(
  schema-cetz(
    cetz.canvas({
      import cetz.draw: content
      cadre-zone(-8, 0.95, 8, -0.75, zone-serveur)
      content((-7.85, 0.85), anchor: "north-west")[*Préparation*, toutes les 15~minutes]
      boite(-6.3, -0.15, 2.7, 0.9)[Fichiers \ des partages]
      boite(-2.1, -0.15, 2.7, 0.9)[Extraits de \ 1~000~caractères]
      boite(2.1, -0.15, 2.7, 0.9)[Vecteurs \ (`bge-m3`)]
      boite(6.3, -0.15, 2.7, 0.9)[8 bases, une \ par partage]
      for x in (-6.3, -2.1, 2.1) { fleche((x + 1.35, -0.15), (x + 2.85, -0.15)) }

      cadre-zone(-8, -1.75, 8, -3.6, zone-serveur)
      content((-7.85, -1.85), anchor: "north-west")[*À chaque question*]
      boite(-6.55, -3, 2.4, 0.9)[Question]
      boite(-3.15, -3, 2.7, 0.9, fond: fond-parefeu)[*Bases permises* \ à la personne]
      boite(0.3, -3, 2.7, 0.9)[2~extraits \ par base]
      boite(3.6, -3, 2.4, 0.9)[Modèle \ (Ministral)]
      boite(6.7, -3, 2.2, 0.9)[Réponse \ et sources]
      fleche((6.3, -0.6), (6.3, -1.25), (-3.15, -1.25), (-3.15, -2.55))
      fleche((-5.35, -3), (-4.5, -3))
      fleche((-1.8, -3), (-1.05, -3))
      fleche((1.65, -3), (2.4, -3))
      fleche((4.8, -3), (5.6, -3))
    }),
  ),
  caption: [Fonctionnement de l'assistant : les droits s'appliquent avant le modèle],
) <fig-rag>

Un _vecteur_ est une suite de nombres qui représente le sens d'un texte : la
recherche trouve un passage même si la question emploie d'autres mots. Le RAG est
celui d'Open WebUI : en écrire un obligerait à refaire la connexion à l'annuaire,
les droits et les citations, avec plus de risques de fuite.

#tableau(
  (auto, 1fr),
  ([Élément], [Choix]),

  [Droits],           [Tirés de la matrice des partages, sans seconde liste ; groupes relus dans l'annuaire à
                       chaque connexion, sessions de 8~heures au plus],
  [Compte],           [`svc-ia`, sans groupe, sur un partage caché en lecture seule, accepté depuis
                       IA01 seul],
  [Mise à jour],      [Toutes les 15~minutes : fichiers nouveaux, modifiés et supprimés, et droits],
  [Chiffrement],      [Copie des documents sur un volume LUKS2 déverrouillé par le TPM, comme sur FS01 (mesure~13)],
  [Utilisateurs],     [Comptes de travail du domaine (LDAPS), depuis les postes (F38) ; ni envoi de
                       fichier ni recherche sur Internet],
  [Sortie],           [Internet interdit par systemd aux deux services de l'assistant ; une réponse ne peut pas
                       faire appeler un autre site au navigateur],
  [Traces],           [Qui interroge l'assistant et quand, envoyé au SIEM ; pas le texte des questions],
)

#block(sticky: true)[*Limites :*]
- IA01 contient une copie de tous les partages, et son administrateur local peut
  tout y lire : elle se protège comme FS01 ;
- FS01 voit les lectures de `svc-ia`, pas la personne qui pose la question ;
- un droit retiré ne vaut qu'à la connexion suivante, 8~heures au plus tard, et
  les réponses déjà reçues restent dans l'historique de la personne ;
- le modèle peut se tromper : la source citée permet de vérifier ;
- il ne voit que quelques extraits : il répond mal aux questions qui portent sur tous
  les fichiers, comme un total de factures ;
- sans carte graphique, une réponse demande 22 à 52~secondes dans les tests
  (4 si la question vient d'être posée), et plus encore pour la Direction, qui lit six partages ; une seule
  question est traitée à la fois ;
- le certificat est autosigné ; Ollama et Open WebUI ne sont pas des paquets
  Debian : leurs mises à jour se font en changeant la version dans le code.


// ------------------------------------------------------------------
== Tests
// ------------------------------------------------------------------
// Données : data/tests.yaml (mission 5)
#tests-mission(5)
