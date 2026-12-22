# Étape 7 — Le poste client CLIENT01

Cette étape crée CLIENT01, un poste utilisateur sous Ubuntu Desktop, joint au domaine.

Détails : [docs/labo/etape-7-client.md](../../docs/labo/etape-7-client.md).

## Ce que fait OpenTofu (`tofu/`)

Il crée la VM `client01` (Ubuntu 26.04, 2 vCPU, 4 Gio) avec une seule carte, dans la zone POSTES. Son adresse n'est pas fixée ici : FW01 la lui donne par DHCP, toujours la même.

```mermaid
flowchart LR
    client["VM client01<br/>DHCP"]
    ovs["VM ovs<br/>VLAN 30"]
    fw["FW01<br/>passerelle 10.50.30.1"]

    client -- "seg-cli" --- ovs
    ovs --- fw
    fw -. "bail DHCP : 10.50.30.100" .-> client
```

Tout est dans `client.tf`, qui appelle le module [`debian_vm`](../modules/debian_vm/README.md).

## Ce que fait Ansible (`ansible/`)

FW01 bloque normalement SSH vers les postes. `client:up` ouvre donc la règle temporaire F21, travaille, puis la referme même en cas d'échec.

```mermaid
flowchart LR
    open["Ouvre F21<br/>sur FW01"]
    tofu["OpenTofu<br/>crée la VM"]
    role["Rôle client<br/>configure le poste"]
    verify["Contrôles<br/>et preuve"]
    close["Referme F21"]

    open --> tofu --> role --> verify --> close
```

Le rôle `client` :

1. installe le bureau Ubuntu et les outils du domaine ;
2. active les mises à jour de sécurité quotidiennes ;
3. prend l'heure de DC01, puis joint le poste au domaine, dans l'OU `Postes` ;
4. laisse les comptes du domaine ouvrir une session, sauf les administrateurs du domaine ;
5. retire du groupe `sudo` tout le monde sauf le compte local `ubuntu` ;
6. ferme le pare-feu local, sauf SSH depuis la zone ADMIN.

## Lancer

```bash
mise run client:up   # F21, OpenTofu, Ansible, contrôles et preuve

# Contrôles seuls
mise run firewall:open-f21
mise run client:verify
mise run firewall:close
```
