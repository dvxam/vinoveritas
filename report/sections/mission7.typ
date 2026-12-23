// ==================================================================
// Mission 7 -- Supervision, journalisation et détection
// ==================================================================
#import "../macros.typ": *
#import "../tracabilite.typ": *

= Mission 7 -- Journalisation, supervision et détection <m7>

Sécuriser une infrastructure ne suffit pas si personne ne voit qu'un service
tombe en panne ou qu'un fichier sensible est modifié. Deux outils
complémentaires répondent à ces deux besoins :
- la *supervision de disponibilité* (*SUPERVISION01*, Zabbix), déjà déployée
  et vérifiée, qui alerte dès qu'une machine ne répond plus, qu'un service
  critique s'arrête ou qu'un disque se remplit (enjeu de disponibilité de
  novembre-décembre) ;
- la *journalisation et détection de sécurité* (*SIEM01*, Wazuh), chargée de
  centraliser les journaux hors des machines surveillées et de lever des
  alertes sur les comportements suspects (`R7` exfiltration, `R12` fraude au
  RIB).


// ------------------------------------------------------------------
== Supervision de disponibilité (SUPERVISION01) <m7-supervision>
// ------------------------------------------------------------------
=== Architecture et sécurité

SUPERVISION01 est une VM Debian~13 hors domaine (`10.50.20.40/24` dans le
VLAN~20 `SERVEURS`, 2~vCPU, 4~Gio de mémoire, disque 30~Gio), déployée par
#gh-dossier("infra/8-supervision") avec *Zabbix 7.0 LTS*.

- *Serveur cloisonné* : base PostgreSQL en écoute locale uniquement (jamais
  exposée sur le réseau), console web Apache en *HTTPS uniquement* (port~80
  fermé), accessible depuis la seule zone `ADMIN` (flux `F29`, pare-feu
  local `nftables`). Le mot de passe par défaut du compte `Admin` est
  remplacé au premier déploiement (secret conservé hors Git dans
  `infra/ansible/secrets/`).
- *Agents en mode actif uniquement* : chaque machine surveillée exécute un
  agent qui initie les connexions vers SUPERVISION01 sur TCP~10051 (flux
  `F28`) et *n'écoute sur aucun port*. SUPERVISION01 n'ouvre donc jamais de
  connexion vers les autres zones, ce qui préserve strictement l'isolement
  de la matrice des flux (en particulier `X8` et `X7`).
- *Chiffrement de bout en bout* : tous les échanges entre agents et serveur
  sont chiffrés par une clé pré-partagée (PSK), stockée en mode `0640`
  (`root:zabbix`) sur chaque hôte ; le serveur refuse tout agent non
  authentifié.

=== Machines, services et alertes suivis

En plus des métriques système du modèle Linux (processeur, mémoire, espace
disque, trafic réseau), la table de configuration surveille les services et
ports critiques de chaque machine :

#tableau(
  (auto, 1fr, auto),
  ([Machine], [Services systemd surveillés], [Ports TCP testés]),
  taille: petit,

  [FW01],          [`nftables`, `kea-dhcp4-server`, `unbound`, `chrony`, `rsyslog`], [—],
  [OVS],           [`ovsdb-server`, `ovs-vswitchd`], [—],
  [ADMIN01],       [`ssh`], [—],
  [DC01],          [`samba-ad-dc`, `chrony`], [53, 88, 389, 445],
  [FS01],          [`smbd`, `winbind`, `chrony`], [445],
  [CLIENT01],      [`sssd`, `ufw`, `chrony`], [—],
  [SUPERVISION01], [`zabbix-server`, `postgresql`, `apache2`], [—],
  [PORTAIL01],     [`nginx`, `chrony`], [443],
  [NEXTCLOUD01],   [`apache2`, `postgresql`, `redis-server`, `chrony`], [443],
  [IA01],          [`ollama`, `open-webui`, `nginx`], [443],
)

Trois familles de déclencheurs lèvent une alerte dans la console :
- *machine muette* : absence de signe de vie de l'agent (4 à 5~minutes) ;
- *service arrêté ou port fermé* : deux contrôles consécutifs en échec
  (intervalle de 30~secondes) ;
- *saturation disque* : occupation supérieure à 80~% pendant 5~minutes
  (alerte) ou 90~% (critique).

*Limite de maquette* : les alertes sont consultées dans la console web
(tunnel `https://localhost:8443` depuis la zone ADMIN) ; l'envoi par
courriel demande un relais SMTP externe, non déployé dans le labo.

=== Preuve de conformité

Les contrôles en lecture seule (`verify.yml` des rôles `zabbix_server` et
`zabbix_agent`, preuve complète en #ref(<preuve-supervision>),
#section(<annexe-preuves>)) valident les services de SUPERVISION01, la
console HTTPS seule, le refus du mot de passe par défaut d'`Admin`,
l'absence de port d'écoute sur les agents, les droits `0640` de la clé PSK,
la remontée chiffrée de huit machines, dont IA01, et l'état sans erreur de leurs
28~contrôles de services et de ports. PORTAIL01 et NEXTCLOUD01 sont déclarés,
mais leurs agents restent à installer. Les captures datent d'avant l'ajout d'IA01.

#capture("m7-01-zabbix-tableau-de-bord.png", [Tableau de bord de Zabbix : sept
  machines suivies, un seul problème ouvert, de niveau information, sur FW01])


// ------------------------------------------------------------------
== Journalisation et détection de sécurité (SIEM01) <m7-siem>
// ------------------------------------------------------------------
L'étape~9 (#gh-dossier("infra/9-siem")) met en œuvre *SIEM01* avec *Wazuh
4.14* (`10.50.20.30/24` dans le VLAN~20 `SERVEURS`, 4~vCPU, 8~Gio, disque
50~Gio), les agents sur les machines du labo (`OVS`, `ADMIN01`, `DC01`,
`FS01`, `SUPERVISION01`, `CLIENT01`, `PORTAIL01`, `NEXTCLOUD01`, `IA01`), la réception syslog de FW01 (`F26`) et
les décodeurs et règles sur mesure (`100100`–`100143`) :
- *FW01* transmet les journaux noyau (refus `fw01 drop`) et
  d'authentification vers `10.50.20.30:514/udp` (`F26`, vérifié dans
  #ref(<preuve-fw01>)) ;
- *DC01* active l'audit JSON de Samba AD (`auth_json_audit` et
  `dsdb_json_audit`) pour détecter les échecs répétés, verrouillages de
  comptes (`R3`) et changements sur les groupes privilégiés (`R5`) ;
- *NEXTCLOUD01* signale les mots de passe refusés, les codes refusés (niveau~10 :
  le mot de passe était bon, il est peut-être volé) et les échecs répétés d'une
  même adresse (`R16`) ;
- *FS01* journalise les accès et modifications sur `RH`, `Comptabilite`,
  `Commercial` et `FacturesClients` (`full_audit`) et active la surveillance d'intégrité temps
  réel (`syscheck`) sur `/srv/partages/Comptabilite` (`R12`, fraude au RIB,
  sans copier le contenu des fichiers dans les alertes).

SIEM01 est déployé et ses six agents sont actifs. FW01, sans agent, passe par
syslog (`F26`) ; BACKUP01 n'a pas encore d'agent (`F24`).

#capture("m7-02-wazuh-agents.png", [Agents Wazuh : six machines actives, cinq sous
  Debian et CLIENT01 sous Ubuntu])
#capture("m7-03-wazuh-alertes.png", [Alertes Wazuh sur 24~heures : échecs et succès
  d'authentification, niveaux d'alerte et machines d'origine])
#capture("m7-04-wazuh-integrite.png", [Surveillance d'intégrité (`syscheck`) : une
  modification de fichier détectée sur DC01 et une sur FS01])

#todo[preuve `siem-verify.txt`, plan de
journalisation détaillé, exemples d'événements et scénarios documentés]


// ------------------------------------------------------------------
== Tests
// ------------------------------------------------------------------
#barre-avancement(mission: 7)

#tests-mission(7)
