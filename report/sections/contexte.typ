// ==================================================================
// Contexte
//
// Questions encore ouvertes : aucune.
// ==================================================================
#import "../macros.typ": *

= Contexte


// ------------------------------------------------------------------
== L'entreprise : Vino Veritas
// ------------------------------------------------------------------
*Vino Veritas* est une maison de négoce en vins installée à Bordeaux, sur
un *site unique* qui réunit les bureaux et le chai de stockage. Elle achète
des vins auprès de châteaux et de viticulteurs de la région, puis les
revend à deux types de clients professionnels :
- des *restaurants et cavistes* ;
- la *grande distribution*, en gros volumes.

L'entreprise compte 30 collaborateurs. Autour des quatre services supports
(Direction, Ressources humaines, Comptabilité, Informatique) travaillent
les équipes *commerciales* et *logistiques* (préparation des commandes).
Quelques commerciaux sont *itinérants* et passent une partie de leur temps
en tournée chez les clients.

*3 enjeux forts* :

- *Disponibilité* : les mois de novembre et décembre représentent une part
  importante du chiffre d'affaires (fêtes de fin d'année). Une
  indisponibilité du serveur de fichiers durant cette période bloquerait
  les commandes et les livraisons au pire moment. Il ne suffit donc pas
  d'éviter les pannes : il faut pouvoir remettre rapidement en service un
  serveur perdu.

- *Confidentialité* : les tarifs négociés, les marges et le fichier clients
  sont des informations stratégiques face aux concurrents. Les dossiers du
  personnel ne doivent pouvoir être accédés que par les membres du service
  Ressources humaines car ils contiennent des données personnelles soumises
  au RGPD.

- *Intégrité* : la Comptabilité règle de nombreux fournisseurs par
  virement. Une coordonnée bancaire modifiée frauduleusement (fraude au
  RIB) a un impact financier direct.


// ------------------------------------------------------------------
== Situation actuelle et audit
// ------------------------------------------------------------------
L'informatique s'est construite au fil de la croissance, sans plan
d'ensemble :
- pas de domaine, chaque poste est géré séparément avec des comptes
  locaux ;
- les documents sont stockés sur un NAS.

Un audit de sécurité récent a rendu des conclusions défavorables :

#tableau(
  (1fr, 1fr),
  ([Constat de l'audit], [Conséquence]),

  [Un compte et un mot de passe partagés par toute la Comptabilité, notés
   sous les écrans],
  [Impossible de savoir qui a fait quoi ; un mot de passe volé ouvre
   l'accès à tout le service],

  [Tous les utilisateurs sont administrateurs de leur poste],
  [Un logiciel malveillant ouvert par un utilisateur obtient tous les
   droits sur la machine],

  [Tous les dossiers du NAS, y compris ceux des RH et les salaires, sont
   lisibles par tout le monde],
  [Fuite de données personnelles et de données stratégiques],

  [Une seule sauvegarde, sur un disque USB branché en permanence et jamais
   testée],
  [Un ransomware chiffrerait aussi la sauvegarde ; aucune garantie
   qu'elle fonctionne],
)


// ------------------------------------------------------------------
== Périmètre technique
// ------------------------------------------------------------------
#tableau(
  (auto, auto, 1fr),
  ([Composant], [Logiciel], [Rôle]),

  [Hyperviseur],         [KVM/libvirt (VM Debian 13 \ sur Google Cloud)],
                         [Hébergement des machines virtuelles (maquette uniquement)],
  [Pare-feu / routeur],  [FW01 (VM Debian 13, nftables)],
                         [Filtrage entrant, sortant et entre zones ; routage ; NAT ;
                          DHCP des postes],
  [Commutateur virtuel], [Open vSwitch (VM Debian 13)],
                         [Commutation et segmentation en VLAN],
  [DC01],                [Debian 13 (Samba AD)], [Annuaire (contrôleur de domaine Active Directory) et DNS],
  [FS01],                [Debian 13 (Samba)],    [Serveur de fichiers, membre du domaine],
  [CLIENT01],            [Ubuntu Desktop 26.04 LTS], [Poste utilisateur joint au domaine],
  [ADMIN01],             [Debian 13],            [Poste d'administration dédié, hors domaine],
  [BACKUP01],            [Debian 13],            [Serveur de sauvegarde, hors domaine],
  [SIEM01],              [Debian 13 (Wazuh)],
                         [Collecte et analyse des journaux de sécurité, détection],
  [SUPERVISION01],       [Debian 13 (Zabbix)],
                         [Supervision : disponibilité des machines et des services],
  [PORTAIL01],           [Debian 13 (nginx)],
                         [Entrée de l'accès distant, en DMZ, hors domaine],
  [NEXTCLOUD01],         [Debian 13 (Nextcloud)],
                         [Accès distant des commerciaux aux fichiers, en DMZ, hors domaine],
  [IA01],                [Debian 13 (Ollama, Open WebUI)],
                         [Assistant local sur les documents des partages, hors domaine],
)

Toutes les machines sont sous Linux : Debian~13 pour les serveurs,
Ubuntu Desktop pour le poste utilisateur. Le domaine reste un domaine
Active Directory (`vinoveritas.local`), servi par Samba.

SIEM01 sert à vérifier que les RIB fournisseurs ne sont pas modifiés (R12)
et à repérer une exfiltration depuis l'intérieur (R7). Il garde aussi une
copie des journaux hors des machines surveillées.

=== Écart au sujet <ctx-ecart>

Le sujet prévoit une infrastructure Windows : pfSense comme pare-feu,
Windows Server 2022 pour le contrôleur de domaine et le serveur de
fichiers, Windows~11 pour le poste client. Cette maquette les remplace par
des équivalents libres :

#tableau(
  (3.2cm, 1fr, 1.3fr),
  ([Prévu par le sujet], [Retenu], [Ce qui change]),
  taille: petit,

  [pfSense], [FW01 : Debian 13, nftables, Kea (DHCP), Unbound (DNS)],
  [Règles écrites en texte et versionnées ; plus d'interface web
   (administration en SSH seulement)],
  [DC01 sous Windows Server 2022], [DC01 : Debian 13, Samba AD],
  [Même domaine AD, mêmes OU, comptes et groupes ; niveau fonctionnel
   2008~R2, pas de _Protected Users_ ni de LAPS, pas de GPO appliquées
   (réglages posés par Ansible)],
  [FS01 sous Windows Server 2022], [FS01 : Debian 13, Samba membre du domaine],
  [ACL POSIX à la place des droits NTFS ; mêmes groupes AGDLP],
  [CLIENT01 sous Windows 11], [CLIENT01 : Ubuntu Desktop 26.04 LTS (SSSD)],
  [Jonction par `realm` ; pare-feu `ufw` ; mises à jour automatiques],
)

Les missions, les risques et les identifiants restent ceux du sujet ; les
mesures propres à Windows ont un équivalent ou une compensation, indiqués
dans chaque mission.

#todo[justification de l'écart au sujet et accord de l'enseignant]

=== Méthode de déploiement (IaC) <ctx-iac>

Toute la maquette est décrite sous forme de code dans le dépôt
#link(depot-github)[`dvxam/vinoveritas`] (#gh-dossier("infra")) : *OpenTofu*
crée la VM hôte sur Google Cloud, les réseaux libvirt et les machines
virtuelles ; *Ansible* configure chaque système (extraits et liens en
#section(<annexe-iac>)). Chaque rôle inclut un contrôle en lecture seule
(`verify.yml`), dont la sortie complète figure en #section(<annexe-preuves>),
et un second passage sans changement (`changed=0`) confirme que la
configuration en place correspond bien à la cible.
