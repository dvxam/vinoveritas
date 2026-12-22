// ==================================================================
// Mission 6 -- Poste client
// ==================================================================
#import "../macros.typ": *
#import "../tracabilite.typ": *

= Mission 6 -- Poste client <m6>

Le poste de travail est la porte d'entrée la plus exposée d'une PME : c'est
là que les collaborateurs ouvrent leurs courriels, naviguent sur Internet et
accèdent aux partages. L'audit initial a montré que tous les collaborateurs
étaient administrateurs de leur poste (`R1`, `R2`), ce qui donnait à tout
logiciel malveillant le contrôle complet de la machine. Cette mission
documente le poste type *CLIENT01* (Ubuntu Desktop 26.04 LTS), déployé et
durci automatiquement dans #gh-dossier("infra/7-client").


// ------------------------------------------------------------------
== État avant / après
// ------------------------------------------------------------------
#tableau(
  (2.8cm, 1fr, 1fr),
  ([Domaine], [Avant (constat d'audit)], [Après (CLIENT01)]),
  taille: petit,

  [Identité et session],
  [Postes autonomes avec comptes locaux ; compte partagé en Comptabilité],
  [Joint au domaine `vinoveritas.local` (`OU=Postes`) ; comptes nominatifs
   gérés par l'annuaire, dossier personnel créé à la première connexion],

  [Droits administrateur],
  [Tous les utilisateurs sont administrateurs de leur poste (`R1`, `R2`)],
  [Aucun compte ni groupe du domaine dans `sudo` ; seul le compte local de
   maintenance (`ubuntu`) détient les droits d'administration],

  [Comptes `adm-`],
  [Pas de séparation entre usage courant et administration (`R5`)],
  [Ouverture de session refusée aux membres de `Domain Admins` directement
   sur le poste (SSSD)],

  [Réseau et pare-feu],
  [Réseau plat sans pare-feu homogène],
  [Zone `POSTES` (VLAN~30), bail DHCP de FW01 (`10.50.30.100`), DNS et heure
   imposés sur DC01, pare-feu local `ufw` en refus par défaut entrant],

  [Mises à jour et suivi],
  [Mises à jour non encadrées (`R15`), aucune visibilité sur l'état du poste],
  [Mises à jour de sécurité quotidiennes (`unattended-upgrades`) et agent de
   supervision Zabbix actif chiffré],
)


// ------------------------------------------------------------------
== Politiques de durcissement appliquées
// ------------------------------------------------------------------
CLIENT01 est déployé à partir de l'image cloud Ubuntu 26.04 (2~vCPU, 4~Gio
de mémoire, disque 25~Gio, carte graphique `virtio`, une unique carte réseau
sur `seg-cli`). Hors intervention, FW01 bloque tout accès SSH vers la zone
`POSTES` : la commande `mise run up client` ouvre temporairement la règle
`F21`, provisionne la VM, applique le rôle Ansible `client`, exécute les
contrôles en lecture seule puis referme systématiquement `F21`.

Les stratégies habituellement portées par des GPO sous Windows sont posées
de manière reproductible par Ansible :

#tableau(
  (3.2cm, 1fr, auto),
  ([Politique], [Mise en œuvre sur CLIENT01], [Mesure / Risque]),
  taille: petit,

  [Intégration au domaine],
  [Bureau `ubuntu-desktop-minimal`, synchronisation horaire sur DC01 seul
   (pools NTP externes retirés, `F6`), jonction Kerberos/LDAP via `realm
   join` dans `OU=Postes`, authentification SSSD avec création du dossier
   personnel (`pam_mkhomedir`)],
  [Mesure 4 (`R3`)],

  [Retrait des droits admin locaux],
  [Nettoyage automatique du groupe `sudo` : seul le compte local `ubuntu`
   (accès SSH par clé depuis ADMIN) y figure ; aucune directive `%sudoers`
   n'autorise un groupe AD. Compense l'absence de LAPS sous Linux],
  [Mesures 1, 2 (`R1`, `R2`)],

  [Dossiers personnels privés],
  [`HOME_MODE 0700` dans `/etc/login.defs`, suivi par `pam_mkhomedir`, et
   dossiers existants corrigés. Les comptes du domaine partagent le même
   groupe principal (`Domain Users`) : le mode `0750` par défaut d'Ubuntu
   laisserait chacun lire les fichiers des autres utilisateurs du poste],
  [Mesure 5 (`R4`)],

  [Isolement des comptes `adm-`],
  [SSSD configuré avec `access_provider = simple` et
   `simple_deny_groups = domain admins` : un compte d'administration ne peut
   pas ouvrir de session sur un poste utilisateur],
  [Mesure 7 (`R5`)],

  [Pare-feu local (`ufw`)],
  [Politique entrante `deny (incoming)`, seule exception TCP~22 depuis la
   zone `ADMIN` (`10.50.10.0/24`) : double barrière avec la règle temporaire
   `F21` de FW01 et protection contre les déplacements latéraux entre postes],
  [Mesure 1 (`R2`)],

  [Mises à jour de sécurité],
  [Paquet `unattended-upgrades` activé dans
   `/etc/apt/apt.conf.d/20auto-upgrades` (`Update-Package-Lists "1"` et
   `Unattended-Upgrade "1"`)],
  [Mesure 6 (`R15`)],

  [Supervision passive],
  [Agent Zabbix en mode actif uniquement (aucun port ouvert sur le poste,
   flux `F28` chiffré par PSK), surveillant `sssd`, `ufw`, `chrony` et les
   ressources système],
  [Disponibilité],
)


// ------------------------------------------------------------------
== Contrôles et preuves de conformité
// ------------------------------------------------------------------
Les contrôles en lecture seule du rôle `client` (`verify.yml`, preuve
complète en #ref(<preuve-client>), #section(<annexe-preuves>)) confirment
l'adresse DHCP, le DNS et l'heure sur DC01, l'appartenance au domaine dans
`OU=Postes`, le refus des comptes `Domain Admins` par `sssctl user-checks`,
la restriction du groupe `sudo`, l'état de `ufw` et l'activation des mises à
jour automatiques. La remontée de l'agent Zabbix est vérifiée dans
#ref(<preuve-supervision>).

#barre-avancement(mission: 6)

#tests-mission(6)


// ------------------------------------------------------------------
== Écarts, limites et points ouverts
// ------------------------------------------------------------------
#tableau(
  (3.8cm, 4.6cm, 1fr),
  ([Écart ou limite], [Conséquence], [Compensation ou suite prévue]),
  taille: petit,
  marge: 4pt,

  [Stratégies posées par Ansible, pas de GPO natives],
  [Modification appliquée lors du passage d'Ansible (avec `F21`), pas de
   rafraîchissement périodique depuis le contrôleur de domaine],
  [Écart lié à Ubuntu (#section(<m4-gpo>)) ; étude d'ADSys (avec ou sans
   Ubuntu Pro) ouverte],

  [Pas d'antivirus déployé sur CLIENT01],
  [Action « antivirus » de la mesure~2 non encore couverte sur le poste],
  [À trancher : ajout de ClamAV sur CLIENT01 ou compensation documentée
   (droits non admin, `ufw`, agent Wazuh en mission~7)],

  [Verrouillage automatique de session graphique non forcé],
  [Un poste laissé déverrouillé reste accessible physiquement],
  [Piste : réglage GNOME via `dconf` ajouté au rôle `client`],

  [Supports USB non bloqués (`R13`)],
  [Une clé USB externe peut être branchée sur un poste],
  [Risque accepté en mission~1 (mesure~15), atténué par l'absence de droits
   administrateur],

  [Disque du poste non chiffré],
  [Enjeu limité pour des postes fixes sur site unique],
  [À prévoir pour les portables des commerciaux itinérants ; l'accès distant
   (#section(<m2-portail>)) leur évite de copier les partages],
)
