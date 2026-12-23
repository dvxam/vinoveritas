# Étape 12 — L'assistant local (IA01)

Chacun peut poser une question en français, comme « Quand les bureaux ferment-ils en fin d'année ? », et obtenir une réponse tirée des **documents qu'il a le droit de lire**, avec sa source. Le modèle tourne sur une machine de l'entreprise : aucun document ne part chez un fournisseur.

!!! abstract "En bref"
    - **Rôle** : `IA01` fait tourner un petit modèle de langue (Ollama) et sa page web (Open WebUI).
    - **Emplacement** : zone `SERVEURS` (VLAN 20, `10.50.20.50`), hors domaine.
    - **Ce qu'il lit** : les partages de `FS01`, en lecture seule, copiés sur un volume chiffré.
    - **Ce qu'il répond** : à chacun selon ses droits. Les salaires pour RH, pas pour le Commercial.
    - **Qui peut entrer** : les comptes de travail du domaine, depuis les postes.
    - **Risque traité** : données d'un service révélées à un autre, R17 ([Mission 5 — Assistant local](../rapport/mission-5.md#m5-assistant)).
    - **Déployer** : `mise run up ia` + `mise run ia:agents` · **Ouvrir** : `mise run ia:web`

## Le chemin d'une question

```mermaid
flowchart LR
    poste["CLIENT01"]
    subgraph ia["IA01 · VLAN 20"]
        web["Open WebUI<br/>page de chat"]
        modele["Ollama<br/>modèle de langue"]
        index["ia-index<br/>toutes les 15 min"]
    end
    dc["DC01<br/>annuaire"]
    fs["FS01<br/>partages"]

    poste -- "F38 : HTTPS" --> web
    web -- "LDAPS" --> dc
    web -- "question + extraits permis" --> modele
    index -- "SMB 3 chiffré, lecture seule" --> fs
    index -- "une base par partage + droits" --> web
```

1. `ia-index` envoie les fichiers nouveaux ou modifiés à Open WebUI, et retire ceux qui ont disparu.
2. À chaque question, Open WebUI cherche les extraits les plus proches, **seulement dans les bases ouvertes au service de la personne**.
3. Le modèle rédige sa réponse à partir de ces extraits.

## Qui obtient quoi

Chaque partage a sa base de documents. Une base est ouverte aux groupes `GG_` qui peuvent lire le partage : la matrice `shares` sert aux deux, il n'y a pas de seconde liste à tenir.

| Service | Bases consultées, en plus de `Commun` |
|---|---|
| Direction | `Direction`, `Comptabilite`, `FacturesClients`, `Commercial`, `Logistique` |
| RH | `RH` |
| Comptabilité | `Comptabilite`, `FacturesClients` |
| Informatique | `Informatique` |
| Commercial | `Commercial`, `FacturesClients`, `Logistique` |
| Logistique | `Logistique` |

!!! warning "Le modèle ne garde aucun secret"
    Le tri se fait avant lui : un extrait interdit ne lui est jamais envoyé. Lui demander de se taire ne suffirait pas.

!!! note "Changement de service"
    Les groupes sont relus à chaque connexion, et une session dure 8 heures au plus. Les réponses déjà reçues restent dans l'historique de la personne.

## Déployer

**Prérequis** : les étapes 1 à 6 (et 8 et 9 pour les agents).

### Sur un labo déjà déployé

!!! warning "Coupure du labo"
    `OVS` reçoit une carte de plus et redémarre : tout le réseau du labo est coupé un moment. Lire le plan OpenTofu avant de répondre `yes`.

```bash
# OVS : la VM redémarre avec sa nouvelle carte, son disque est conservé
infra/bin/lab apply network -replace=module.ovs.libvirt_domain.vm
mise run ansible network

mise run ansible firewall      # Flux F38
mise run ansible dc            # Nom ia01 dans le DNS
mise run ansible files         # Partage caché Assistant$, sur tous les partages
mise run ansible supervision   # Déclare IA01
mise run ansible siem          # Déclare IA01
```

### Créer IA01

```bash
mise run up ia           # VM, modèles (environ 4 Go à télécharger), page web, index, contrôles
mise run ia:agents       # Agents Zabbix et Wazuh
mise run ia:test-proof   # Ce que chaque service peut demander, et preuve
```

## Utiliser

- **Depuis `CLIENT01`** : `https://ia01.vinoveritas.local`, avec son compte du domaine. Un compte jamais utilisé doit d'abord changer son mot de passe sur le poste.
- **Depuis le Mac** : `mise run ia:web`, puis `https://localhost:8446`.

Le certificat est autosigné : le navigateur affiche un avertissement.

**Vitesse** : sans carte graphique, une réponse a pris 22 à 52 secondes dans les tests du labo (4 si la question vient d'être posée), et les questions sont traitées une par une. Plus un service lit de partages, plus c'est long : la Direction attend le plus. `mise run ia:test-proof` affiche le temps et le nombre de tokens par seconde mesurés sur la VM.

**Vérifier la réponse** : le modèle peut se tromper. Ouvrir la source citée avant de s'appuyer dessus.

## Dépanner

```bash
mise run ssh ia01 sudo journalctl -u ia-index -n 30        # Fichiers indexés ou refusés
mise run ssh ia01 sudo systemctl start ia-index            # Indexer sans attendre
mise run ssh ia01 sudo journalctl -u open-webui -u ollama -n 50
```

Un fichier illisible (protégé par mot de passe, abîmé) est signalé dans le journal sans bloquer les autres.

---

## Sous le capot (détails techniques)

??? info "Machine virtuelle — OpenTofu (`infra/12-ia/tofu/`)"
    - **VM `ia01`** (`ia.tf`, module `debian_vm`) : Debian 13, 4 vCPU, 10 Gio de RAM, disque de 40 Gio, second disque de 10 Gio et TPM 2.0 virtuel.
    - **Réseau** : une carte sur `seg-ia` (VLAN 20, créé à l'étape 2), DNS = `DC01`.

??? info "Volume chiffré — rôle `data_encryption` (partagé avec `FS01`)"
    - **Contenu** : `/var/lib/open-webui`, soit la copie des documents, leur index et les conversations.
    - **LUKS2**, ouvert au démarrage par le TPM. Clé de secours : `infra/ansible/secrets/ia01-luks-recovery-key`, à sauvegarder.
    - Si le volume ne s'ouvre pas, Open WebUI ne démarre pas : rien n'est écrit en clair sur le disque système.

??? info "Modèles — rôle `ollama`"
    - **Réponses** : `ministral-3:3b` en 4 bits. **Recherche** : `bge-m3`, multilingue. Noms dans `host_vars/ia01.yml`.
    - **Conteneur Podman** déclaré par Quadlet (`/etc/containers/systemd/`), version fixée, sur `127.0.0.1:11434`.
    - **Aucune sortie** : `IPAddressDeny=any` bloque Internet. Les modèles sont donc téléchargés avant, par un conteneur temporaire.
    - Les deux modèles restent en mémoire, et le modèle de réponse reçoit autant de threads que la VM a de vCPU : au-delà, il ralentit fortement.

??? info "Page web — rôle `open_webui`"
    - **Réglages** dans `/etc/open-webui/open-webui.env`, toujours prioritaires sur ceux de l'interface.
    - **Connexion** : LDAPS avec certificat vérifié, limitée aux membres d'un groupe `GG_` de l'OU `Utilisateurs` ; les comptes `adm-` et `svc-` sont refusés, et personne ne peut créer de compte.
    - **Fonctions coupées** : envoi de fichiers, recherche sur Internet, exécution de code, partage de conversations. L'administrateur ne lit pas les conversations.
    - **Traces** : qui interroge l'assistant et quand, dans le journal lu par `SIEM01`. Pas le texte des questions, car les réponses contiennent des données confidentielles.
    - Le conteneur ne joint que `DC01`. nginx porte le HTTPS et interdit aux pages d'appeler un autre site : un document piégé ne peut pas faire sortir de données par le navigateur.

??? info "Documents — rôle `file_index`"
    - **Partage `Assistant$`** (étape 6) : caché, en lecture seule, tous les partages, pour `svc-ia` depuis `IA01` seulement. Comme pour `Sauvegarde$`, le compte n'entre dans aucun groupe de la matrice des droits.
    - **`ia-index`** : crée les groupes `GG_` et une base par partage, corrige les droits s'ils ont changé, puis compare les empreintes SHA-256 des `.docx`, `.xlsx`, `.pdf`, `.txt` et `.md` (20 Mo au plus) avec ce qu'Open WebUI contient. Si les partages sont absents ou vides, rien n'est supprimé.
    - Il crée aussi le modèle « Assistant Vino Veritas », le seul que les utilisateurs voient, avec ses consignes.

??? info "Test des droits — `mise run ia:test-proof`"
    - Le script crée un compte temporaire par service dans Open WebUI, sans toucher aux comptes du domaine, puis les supprime.
    - Il interroge directement les huit bases avec chaque compte, puis pose la même question sur un salaire au nom de RH et du Commercial.

??? note "Limites"
    - `IA01` contient une copie de tous les partages, et le compte `admin` de l'assistant peut tout y lire : la protéger comme `FS01`.
    - L'audit de `FS01` voit `svc-ia`, pas la personne qui pose la question.
    - `IA01` n'est pas sauvegardé : tout se reconstruit depuis le code et `FS01`, sauf les conversations.
    - Ollama et Open WebUI ne sont pas des paquets Debian : pour les mettre à jour, changer la version dans `defaults/main.yml` des deux rôles, puis `mise run ansible ia`.
