// ==================================================================
// Mission 4 -- Active Directory et identités
//
// Questions encore ouvertes (à trancher avant le rendu) :
//   - Administrator : le désactiver une fois Ansible passé sur un compte
//     adm- dédié ?
//   - OU Serveurs pour FS01 ?
//   - ADSys (stratégies de groupe sur Ubuntu) : à étudier, certaines
//     règles demandent Ubuntu Pro
// ==================================================================
#import "../macros.typ": *
#import "../tracabilite.typ": *

= Mission 4 -- Active Directory et identités <m4>


// ------------------------------------------------------------------
== Installation du domaine
// ------------------------------------------------------------------
DC01 est une VM Debian~13 (adresse fixe `10.50.20.10/24`, posée par
cloud-init). Ansible la configure depuis la zone ADMIN (flux F11, SSH),
avec le rôle commun `debian_base` (sources APT en HTTPS, SSH par clé
seule, mises à jour automatiques, pare-feu local nftables) puis le rôle
`samba_dc`, qui crée le domaine avec `samba-tool domain provision` :

#tableau(
  (2.8cm, 1fr, 1fr),
  ([Élément], [Valeur], [Pourquoi]),
  taille: petit,

  [Forêt et domaine],
  [`vinoveritas.local`, NetBIOS `VINOVERITAS`, royaume Kerberos
   `VINOVERITAS.LOCAL`],
  [Domaine du contexte],

  [Contrôleur],
  [DC01, seul contrôleur, Samba AD (niveau fonctionnel 2008~R2)],
  [Maquette d'un seul site],

  [DNS],
  [DNS interne de Samba ; DC01 utilise son propre DNS (`127.0.0.1`)],
  [Zone `vinoveritas.local` intégrée à l'annuaire],

  [Redirecteur],
  [FW01 (`10.50.20.1`) pour les noms hors du domaine],
  [Les serveurs n'ont pas le droit d'interroger un DNS sur Internet (seul
   443 sort, F10) ; F9],

  [Heure],
  [chrony sur DC01 prend l'heure de FW01 et la donne au domaine, en
   signant les réponses pour les membres (`ntp_signd` de Samba)],
  [Kerberos refuse un écart de plus de 5~minutes ; F9],

  [Enregistrements fixes],
  [`fw01` `10.50.10.1`, `ovs` `10.50.10.2`, `admin01` `10.50.10.10`,
   `siem01` `10.50.20.30`, `supervision01` `10.50.20.40`, `backup01` `10.50.40.10`],
  [Machines hors du domaine : elles ne s'inscrivent pas elles-mêmes dans
   le DNS],

  [Administration],
  [SSH depuis la zone ADMIN seulement (FW01 et pare-feu local) ;
   `samba-tool` sur DC01, `ldapsearch` et `kinit` depuis ADMIN01],
  [Pas de console Windows : l'annuaire se gère en ligne de commande et
   par Ansible (F11)],
)

Les enregistrements fixes portent l'adresse des machines dans leur zone,
jamais celle de leur lien temporaire : `ssh ovs` depuis ADMIN01 mène à
l'interface `mgmt` d'OVS (F14). ADMIN01 utilise DC01 comme DNS (F12), avec
`vinoveritas.local` en suffixe de recherche.

Le mot de passe d'Administrator est aléatoire, créé au premier passage
d'Ansible et rangé hors du dépôt (`infra/ansible/secrets/`).

Contrôle (`verify.yml` du rôle `samba_dc`) : DC01 est contrôleur du
domaine ; il résout un nom du domaine et un nom Internet (par le
redirecteur) ; chaque machine hors du domaine a son adresse dans les zones.

#capture("m4-01-dns.png", [Domaine et DNS (`samba-tool dns query`)])


// ------------------------------------------------------------------
== Unités d'organisation
// ------------------------------------------------------------------
#tableau(
  (auto, 1fr, auto),
  ([OU], [Contenu], [Créée par]),
  taille: petit,

  [`Utilisateurs`],
  [Une sous-OU par service : Direction, RH, Comptabilite, Informatique,
   Commercial, Logistique],
  [`ad_directory`],
  [`Administrateurs`], [Comptes d'administration `adm-`],        [`ad_directory`],
  [`Groupes`],         [Groupes d'accès `GG_` et `DL_` (mission~5)], [`ad_directory`],
  [`Postes`],          [Postes de travail (CLIENT01)],           [`ad_directory`],
  [`Services`],        [Compte `svc-backup`, utilisé par BACKUP01], [`ad_directory`],
)

Les comptes d'administration sont dans une OU à part, et les postes aussi :
les réglages propres à chacun peuvent les viser sans toucher au reste.

Une OU par service sert à déléguer la gestion d'un service, pas à donner
des droits : les droits sur les fichiers passent par les groupes
(mission~5).

DC01 reste dans `Domain Controllers`, l'OU par défaut des contrôleurs. FS01
est dans `Computers`, le conteneur par défaut.

#capture("m4-02-ou.png", [Unités d'organisation (`samba-tool ou list`)])


// ------------------------------------------------------------------
== Comptes
// ------------------------------------------------------------------
Un compte nominatif par personne (R3 : fin du compte partagé), au format
`prenom.nom` sans accent (20~caractères max, `adm-` compris). Quinze comptes
représentatifs couvrent les six services : Direction (2), RH (2),
Comptabilité (3), Informatique (2 + 2 comptes `adm-`), Commercial (3) et
Logistique (3) — voir #link(<annexe-comptes>)[l'annuaire complet des 15 comptes]
en #section(<annexe-comptes>). Chaque compte est rangé dans l'OU de son
service et membre du groupe global `GG_<service>` (mission~5).

Le rôle `ad_directory` déduit le compte, son OU et son groupe à partir de
cette liste, décrite une seule fois dans les variables communes du labo
(extraits en #section(<annexe-ad>)). *Mot de passe initial* : déduit du
login (`Sophie.Morel-2026` pour `sophie.morel`), conforme à la politique
ci-dessous et à changer à la première connexion
(`--must-change-at-next-login`). Seul un nouveau compte reçoit un mot de
passe initial : relancer le playbook ne touche pas au mot de passe qu'un
utilisateur a déjà choisi.

*Limite* : ce mot de passe se devine, y compris pour les comptes `adm-`. Tant
que la première connexion n'a pas eu lieu, un autre que son titulaire peut
prendre le compte (R3, R5). C'est une facilité de la maquette ; en production,
il serait aléatoire et remis en main propre.

*Politique de mots de passe* (mesure 4), posée par `samba-tool domain
passwordsettings` : 12~caractères minimum, complexité exigée, historique
de 12~mots de passe, verrouillage après 5~échecs pendant 15~minutes.

#capture("m4-03-comptes.png", [Comptes du domaine sur DC01, vus dans LDAP Account
  Manager : comptes de travail, comptes `adm-`, `svc-backup` et comptes intégrés])
#capture("m4-06-client01-premiere-connexion.png", [Première connexion de
  `marc.blanc` sur CLIENT01 : le changement du mot de passe initial est exigé (T4).
  Il n'aboutit pas dans cet essai, l'ancien mot de passe ressaisi étant refusé])


// ------------------------------------------------------------------
== Comptes d'administration (mesure 7, R5)
// ------------------------------------------------------------------
Les membres du service Informatique ont deux comptes :
- un *compte de travail* (`thomas.bernard`), sans aucun droit
  d'administration, pour la messagerie et les fichiers ;
- un *compte d'administration* (`adm-thomas.bernard`), membre de
  `Domain Admins`, utilisé seulement depuis ADMIN01.

Un courriel piégé ouvert avec le compte de travail ne donne donc pas les
droits d'administrateur du domaine. `Domain Admins` ne contient que
`Administrator` (utilisé par Ansible) et les comptes `adm-`
(`adm-thomas.bernard`, `adm-lea.girard`) : le playbook retire toute autre
entrée et le vérifie (constat de l'audit : utilisateurs administrateurs).
Les membres de `Domain Admins` ne peuvent pas ouvrir de session sur les
postes (#section(<m4-client01>)).

*Limites de Samba* : le niveau fonctionnel 2008~R2 n'offre ni le groupe
_Protected Users_ ni les silos d'authentification, qui empêcheraient la
mise en cache des identifiants d'administration. Compensation : comptes
`adm-` refusés sur les postes, administration en SSH depuis ADMIN01
uniquement.


// ------------------------------------------------------------------
== Jonction de CLIENT01 <m4-client01>
// ------------------------------------------------------------------
CLIENT01 (Ubuntu Desktop 26.04 LTS) part de l'image cloud d'Ubuntu, sur
laquelle Ansible installe le bureau. Il reçoit son adresse du DHCP de FW01
(réservation `10.50.30.100`), avec DC01 comme DNS : il trouve donc le
domaine sans réglage sur le poste. FW01 ne laisse passer SSH vers les
postes que pendant l'intervention (règle temporaire F21, ouverte et
refermée par `mise run up client`).

Rôle `client`, depuis la zone ADMIN :
+ jonction au domaine avec `realm join`, directement dans l'OU `Postes` ;
  ouverture de session par SSSD, dossier personnel créé à la première
  connexion ;
+ accès refusé aux membres de `Domain Admins` (`access_provider = simple`,
  `simple_deny_groups`), mesure 7 ;
+ droits d'administration (`sudo`) réservés au compte local d'Ansible :
  aucun compte du domaine n'est administrateur du poste (constat de
  l'audit, mesures 1 et 2, R1, R2) ;
+ pare-feu `ufw` (SSH depuis ADMIN seulement) et mises à jour de sécurité
  automatiques (`unattended-upgrades`).

Contrôle (`verify.yml` du rôle `client`) : membre du domaine, dans l'OU
`Postes` ; adresse et DNS reçus du DHCP, DNS = DC01 ; groupe `sudo` réduit
au compte local ; `Domain Admins` refusés.

Déroulé : `mise run up client` ouvre F21, configure et contrôle CLIENT01,
puis referme F21 (tests T15 et T16 de la mission~3).

#capture("m4-04-client01-domaine.png", [Poste joint au domaine (`realm list`)])
#capture("m4-05-client01-admins.png", [Administrateurs du poste (groupe `sudo`)])


// ------------------------------------------------------------------
== Stratégies de groupe <m4-gpo>
// ------------------------------------------------------------------
Samba stocke les GPO, mais il faut les outils Windows pour les écrire, et
Ubuntu ne les applique pas sans ADSys. Les réglages que des GPO porteraient
sur Windows sont donc posés par Ansible : politique de mots de passe sur
DC01, comptes `adm-` refusés et `sudo` restreint sur les postes, pare-feu
local partout.

#todo[ADSys sur CLIENT01 (règles disponibles sans Ubuntu Pro, à vérifier) ;
durcissement du poste (mission~6)]


// ------------------------------------------------------------------
== Sauvegarde et restauration de l'annuaire <m4-sauvegarde>
// ------------------------------------------------------------------
Sans DC01, plus personne n'ouvre de session (R8). Chaque nuit,
`samba-tool domain backup offline` produit une archive de l'annuaire, des
secrets du domaine et de SYSVOL, avec sa somme SHA-256. Elle est conservée
7~jours, dans un dossier réservé à `root` (mesure~9).

Le test T9 restaure une archive neuve dans un dossier isolé, sans toucher
au domaine en service, et y retrouve les OU, les comptes, `Domain Admins` et
SYSVOL.

*Limites :*
- les archives restent sur DC01, non chiffrées, jusqu'à leur copie par
  BACKUP01 (mesure~3, #section(<m5-dispo>)), chaque nuit ;
- le test valide le contenu de l'archive, pas la remise en service complète
  d'un contrôleur sur une machine neuve.


// ------------------------------------------------------------------
== Étude MFA <m4-mfa>
// ------------------------------------------------------------------
Un mot de passe volé par phishing (R3) suffit à ouvrir un compte. Un second
facteur demande en plus un objet que l'attaquant n'a pas. Où l'exiger ?

#tableau(
  (3.4cm, auto, 1fr),
  ([Accès], [MFA], [Raison]),
  taille: petit,

  [Accès distant (NEXTCLOUD01)], [*Oui, imposée à tous*],
  [Joignable de l'extérieur : le mot de passe serait la seule barrière (R16)],
  [Poste d'administration (ADMIN01)], [Prévue, *non réalisée*],
  [Ouvre toute l'infrastructure (R5). Aujourd'hui : SSH par clé seulement,
   depuis la zone ADMIN],
  [Postes du domaine (CLIENT01)], [Non],
  [Kerberos et SSSD n'offrent pas de code à usage unique avec Samba AD ;
   l'accès suppose d'être dans les locaux],
)

*Méthode retenue : le code à usage unique (TOTP)*, six chiffres recalculés
toutes les 30~secondes par une application du téléphone (Aegis, Google ou
Microsoft Authenticator). La norme est ouverte (RFC~6238), gratuite, et marche
sans réseau. Le SMS est payant et détournable ; une clé FIDO2 résiste mieux au
phishing, mais il faut en acheter une par personne.

*Parcours* (`user_ldap` et `twofactor_totp` de Nextcloud) :
+ le commercial saisit son identifiant et son mot de passe du domaine, que
  DC01 vérifie en LDAPS (F32) ;
+ à la première connexion, un QR code s'affiche : il le scanne, puis confirme
  avec un premier code ;
+ ensuite, le code est demandé à chaque connexion, et ne sert qu'une fois.

#capture("m4-07-nextcloud-qr.png", [Nextcloud : enregistrement du téléphone par
  QR code])
#capture("m4-08-nextcloud-code.png", [Nextcloud : demande du code à six chiffres])
#capture("m4-09-nextcloud-fichiers.png", [Nextcloud : partages ouverts au service
  Commercial, en lecture seule])

*Pas de contournement* : le mot de passe seul est refusé partout, y compris par
WebDAV. L'application mobile passe par la même page, puis garde un jeton propre
à l'appareil, révocable. Nextcloud n'a aucun compte administrateur : tout se
règle par Ansible, en SSH (F36).

*Limites :*
- un faux site qui relaie mot de passe et code en temps réel passe encore :
  la sensibilisation reste nécessaire (mesure~4) ;
- tant qu'un compte n'a pas de téléphone, qui connaît son mot de passe peut
  enregistrer le sien : *l'enregistrement se fait devant l'informatique*, à la
  remise du compte ;
- le mot de passe initial doit d'abord être changé sur un poste : Nextcloud
  refuse un compte qui doit encore le faire ;
- téléphone perdu : l'informatique retire l'ancien enregistrement
  (`occ twofactorauth:disable`).


// ------------------------------------------------------------------
== Tests
// ------------------------------------------------------------------
// Données : data/tests.yaml (mission 4)
#tests-mission(4)
