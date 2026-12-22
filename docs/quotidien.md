# Au quotidien chez Vino Veritas

À quoi ressemble l'informatique de Vino Veritas une fois la sécurisation terminée ? Voici **quatre situations concrètes**, vues du côté des équipes — sans ligne de commande.

---

## 1. Sophie arrive au bureau et ouvre sa session

**Avant l'audit**, plusieurs personnes partageaient le même compte, et tout le monde avait les droits complets sur son ordinateur.

**Aujourd'hui**, Sophie (responsable RH) allume son poste (`CLIENT01`) et saisit son identifiant personnel (`sophie.morel`) ainsi que son mot de passe privé, choisi dès sa première connexion.

- Son poste vérifie son identité auprès de l'annuaire central (`DC01`) : plus de comptes locaux dispersés sur 30 ordinateurs.
- Elle travaille normalement dans ses outils quotidiens, mais **ne peut pas installer de logiciel système**. Si elle ouvre par erreur une pièce jointe piégée, le programme malveillant reste bloqué à son niveau et ne peut pas prendre le contrôle de la machine.
- Après 5 erreurs de mot de passe, le compte se verrouille automatiquement 15 minutes pour empêcher les essais répétés.

*Pour voir comment c'est mis en place : [Étape 5 — Annuaire (DC01)](labo/etape-5-dc.md), [Étape 7 — Poste collaborateur (CLIENT01)](labo/etape-7-client.md) et [Mission 4 du rapport](rapport/mission-4.md).*

---

## 2. Claire et Marc accèdent à leurs dossiers sur le serveur de fichiers

**Avant l'audit**, tous les documents — fiches de paie comprises — étaient rangés sur un NAS lisible par toute l'entreprise.

**Aujourd'hui**, le serveur de fichiers (`FS01`) sépare les dossiers par service. Chaque collaborateur **ne voit même pas** les dossiers auxquels il n'a pas accès, et tous les transferts sur le réseau sont chiffrés.

| Dossier partagé | Qui peut modifier | Qui peut consulter | Invisible pour |
|---|---|---|---|
| **Direction** *(stratégie, marges)* | Direction | — | Tous les autres services |
| **RH** *(contrats, salaires)* | RH | — | Tous les autres services |
| **Comptabilité** *(factures, RIB)* | Comptabilité | Direction | RH, Commercial, Logistique, IT |
| **Commercial** *(clients, tarifs)* | Commercial | Direction | RH, Comptabilité, Logistique, IT |
| **Logistique** *(stocks, livraisons)* | Logistique | Commercial, Direction | RH, Comptabilité, IT |
| **Informatique** *(doc technique)* | Informatique | — | Tous les autres services |
| **Factures clients** *(factures émises)* | Comptabilité | Commercial, Direction | RH, Logistique, IT |
| **Commun** *(notes internes)* | Tous les services | Tous les services | Personne |

- **Claire** (Comptabilité) ouvre ses factures et ses RIB fournisseurs ; elle ne voit pas le dossier RH. Ses accès aux dossiers sensibles sont enregistrés automatiquement.
- **Marc** (Logistique) gère les commandes ; les commerciaux peuvent consulter l'état des stocks sans risquer de modifier un fichier par erreur.
- **Hélène** (Direction) peut consulter les chiffres commerciaux, comptables et logistiques en lecture seule, sans accéder aux dossiers individuels RH.

*Pour les détails techniques et juridiques : [Étape 6 — Serveur de fichiers (FS01)](labo/etape-6-files.md) et [Mission 5 du rapport](rapport/mission-5.md#m5-droits).*

---

## 3. Un serveur ralentit ou s'arrête en plein mois de décembre

**Avant l'audit**, une panne n'était découverte que lorsqu'un collaborateur appelait parce que son dossier ne s'ouvrait plus.

**Aujourd'hui**, la supervision (`SUPERVISION01`, sous Zabbix) surveille en permanence chaque serveur, chaque service essentiel et l'espace disque disponible.

```mermaid
flowchart LR
    fs["Serveur de fichiers<br/>(FS01)"]
    sup["Supervision<br/>(SUPERVISION01)"]
    it["Équipe informatique<br/>(console Zabbix)"]

    fs -- "Envoie son état en continu" --> sup
    sup -- "Alerte en moins de 2 min" --> it
```

- Si le service de partage de fichiers s'arrête, une alerte apparaît en **environ une minute** dans la console de supervision.
- Si un disque dépasse **80 %** de remplissage, l'équipe informatique est prévenue avant la saturation ; au-delà de **90 %**, l'alerte passe en critique.
- Si une machine s'éteint brutalement, l'absence de nouvelles est signalée au bout de **4 à 5 minutes**.
- La supervision ne se confond pas avec la détection d'attaques : **Zabbix** vérifie que tout *fonctionne* ; le serveur de journaux (`SIEM01`, sous Wazuh) repère ce qui est *suspect*.

*Pour voir les alertes et les essais de démonstration : [Étape 8 — Supervision (SUPERVISION01)](labo/etape-8-supervision.md) et [Étape 9 — Détection (SIEM01)](labo/etape-9-siem.md).*

---

## 4. Thomas et Léa (Informatique) interviennent sur l'infrastructure

**Avant l'audit**, l'administration se faisait depuis n'importe quel poste, avec les mêmes comptes que pour lire ses courriels.

**Aujourd'hui**, les tâches d'administration sont strictement séparées du travail quotidien :

1. **Deux comptes distincts** : Thomas lit ses courriels avec `thomas.bernard` (sans privilèges particuliers) et administre l'annuaire avec `adm-thomas.bernard`. Ce compte d'administration est **interdit de connexion** sur les postes bureautiques : même si un poste est compromis, les droits d'administration ne peuvent pas y être volés.
2. **Un seul poste autorisé** : l'administration des serveurs et du pare-feu ne peut se faire que depuis la zone `ADMIN` (`ADMIN01`). Un poste de bureau normal ne peut même pas joindre le port d'administration d'un serveur.
3. **Accès aux postes fermé par défaut** : en temps normal, même la zone `ADMIN` ne peut pas prendre la main sur un poste collaborateur. L'accès n'est ouvert que pendant la durée exacte d'une maintenance, puis refermé automatiquement.
4. **Reconstruction rapide** : toute la configuration des serveurs est écrite sous forme de code. En cas de perte grave d'une machine, elle peut être recréée à l'identique sans repartir de zéro.

*Pour explorer l'organisation complète des zones : [Architecture en un coup d'œil](architecture.md).*
