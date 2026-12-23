# Glossaire

Les termes techniques rencontrés dans cette documentation, expliqués en une phrase simple.

## Réseau et cloisonnement

**Adresse IP**
:   Numéro unique qui identifie une machine sur le réseau (comme un numéro de rue dans un quartier). Chez Vino Veritas, toutes les machines internes commencent par `10.50.`.

**DHCP (Kea)**
:   Service qui attribue automatiquement une adresse IP aux postes collaborateurs quand ils s'allument, sans réglage manuel.

**DNS (Unbound / Samba)**
:   Annuaire qui traduit un nom lisible (comme `fs01.vinoveritas.local`) en adresse IP.

**Matrice de flux**
:   Liste fermée de toutes les communications autorisées entre les zones (`F1` à `F38`). Tout ce qui n'y figure pas est bloqué par défaut.

**NAT**
:   Mécanisme qui permet aux machines du réseau privé interne de sortir sur Internet en partageant une seule adresse de sortie, sans être joignables depuis l'extérieur.

**Open vSwitch (OVS)**
:   Commutateur réseau virtuel : il joue le rôle d'une multiprise intelligente qui sépare les câbles par VLAN.

**Pare-feu (`FW01`, nftables)**
:   Gardien placé entre toutes les zones et vers Internet : il laisse passer les flux autorisés et bloque tout le reste en gardant une trace.

**DMZ**
:   Zone tampon pour les machines de l'accès externe (`PORTAIL01`, `NEXTCLOUD01`). Si l'une est attaquée, le pare-feu l'empêche d'aller plus loin.

**Trunk (802.1Q)**
:   Câble unique entre le commutateur (`OVS`) et le pare-feu (`FW01`) qui transporte le trafic de plusieurs VLAN en collant une étiquette sur chaque paquet pour ne pas les mélanger.

**VLAN (zone réseau)**
:   Cloison virtuelle qui sépare le réseau en quartiers étanches (`ADMIN`, `SERVEURS`, `POSTES`, `SAUVEGARDE`, `DMZ`), même s'ils passent par le même commutateur.

---

## Assistant

**Modèle de langue (LLM)**
:   Programme qui rédige des réponses à partir de textes appris. Celui du labo est petit et tourne sur `IA01`, sans Internet.

**RAG**
:   Méthode qui cherche d'abord les passages utiles dans les documents, puis les donne au modèle avec la question, pour qu'il réponde à partir d'eux. L'assistant du labo fonctionne ainsi ([étape 12](labo/etape-12-ia.md#le-principe-un-rag)).

**Vecteur (*embedding*)**
:   Suite de nombres qui représente le sens d'un texte. Deux textes de sens proche ont des vecteurs proches, ce qui permet de chercher sans avoir les mots exacts.

---

## Identités et fichiers

**MFA et TOTP**
:   Demander deux preuves pour se connecter : le mot de passe, puis un code à six chiffres affiché par une application du téléphone et renouvelé toutes les 30 secondes (TOTP).

**ACL (Access Control List)**
:   Liste de droits posée directement sur un dossier du serveur de fichiers pour dire quel groupe peut lire ou modifier son contenu.

**Active Directory (AD) et Samba AD**
:   Annuaire central qui regroupe tous les utilisateurs, les ordinateurs et les groupes de l'entreprise. Ici, le protocole Active Directory est fourni par le logiciel libre **Samba**.

**AGDLP**
:   Méthode d'organisation des droits : on place les **comptes** dans le groupe de leur **service** (`GG_*`), puis ce groupe dans le groupe d'un **dossier** (`DL_*`). On ne donne jamais un droit directement à une personne.

**Kerberos**
:   Système d'authentification du domaine qui délivre des billets temporaires chiffrés pour prouver son identité sans renvoyer son mot de passe à chaque accès.

**NAS**
:   Boîtier de stockage réseau simple. L'ancien NAS ouvert à tous de Vino Veritas est remplacé par le serveur `FS01`.

**OU (Unité d'organisation)**
:   Dossier de rangement dans l'annuaire Active Directory (un par service : RH, Comptabilité, Commercial, etc.) pour classer comptes et postes.

**SMB 3**
:   Protocole utilisé pour ouvrir les dossiers partagés sur le réseau ; la version 3 chiffre les échanges de bout en bout.

**SSSD / realmd**
:   Logiciels installés sur le poste Ubuntu (`CLIENT01`) pour le rattacher au domaine `vinoveritas.local` et ouvrir des sessions avec les comptes de l'annuaire.

---

## Sécurité et surveillance

**Cockpit**
:   Interface web d'administration locale permettant d'observer les machines virtuelles (sur l'hôte) ou de consulter les fichiers et leurs droits (sur `FS01`) via un tunnel chiffré.

**NTP (chrony)**
:   Service qui synchronise l'horloge de toutes les machines à la seconde près — indispensable pour Kerberos et pour relier les journaux entre eux.

**PSK (Pre-Shared Key)**
:   Clé secrète partagée entre les agents Zabbix et le serveur `SUPERVISION01` pour chiffrer leurs échanges et refuser les agents inconnus.

**SIEM (`SIEM01`, Wazuh)**
:   Serveur qui rassemble et analyse les journaux de sécurité pour détecter une attaque ou une modification anormale (comme un changement suspect de RIB).

**Supervision (`SUPERVISION01`, Zabbix)**
:   Outil qui vérifie en continu la *disponibilité* des machines, des services et des disques, et lève une alerte dès qu'une panne apparaît.

---

## Outils de la maquette (labo)

**Ansible**
:   Outil qui configure automatiquement l'intérieur des machines (paquets, règles pare-feu, comptes, partages) et vérifie qu'elles restent conformes.

**cloud-init**
:   Petit script exécuté au tout premier démarrage d'une machine virtuelle pour lui donner son nom, sa clé SSH et ses réglages réseau.

**IAP (Identity-Aware Proxy)**
:   Sas sécurisé de Google Cloud qui vérifie l'identité Google de l'administrateur avant d'ouvrir un tunnel SSH vers la maquette, évitant d'exposer la moindre adresse publique sur Internet.

**IaC (Infrastructure as Code)**
:   Pratique qui consiste à décrire toute l'infrastructure dans des fichiers versionnés (ici OpenTofu et Ansible) pour pouvoir la reconstruire à l'identique.

**KVM / libvirt**
:   Moteur de virtualisation Linux qui fait tourner les machines virtuelles du labo à l'intérieur de la machine hôte.

**mise**
:   Gestionnaire unique qui installe les bonnes versions des outils du projet et fournit toutes les commandes (`mise run ...`) décrites dans la page [Commandes](commandes.md).

**OpenTofu**
:   Outil qui crée et modifie les ressources d'infrastructure (machine hôte sur Google Cloud, réseaux virtuels et machines virtuelles dans libvirt).
