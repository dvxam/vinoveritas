# Ansible partagé

Ce dossier contient ce que plusieurs étapes ont en commun : la liste des machines, les données du labo et des rôles réutilisables. Il ne se lance pas seul et ne crée pas de VM : ce sont les playbooks des étapes qui s'en servent.

## Qui utilise quoi

```mermaid
flowchart LR
    subgraph shared["infra/ansible"]
        inv["inventory.yml<br/>machines et chemin SSH"]
        vars["group_vars/all.yml<br/>adresses, comptes, partages"]
        base["debian_base"]
        samba["samba_dc"]
        dir["ad_directory"]
        pwd["ad_passwords"]
        files["file_server"]
        cockpit["cockpit"]
        proof["callback_plugins/proof.py<br/>sorties des preuves"]
    end

    all["Étapes 1 à 9"]
    host["Étape 1, hôte"]
    dc["Étape 5, DC01"]
    fs["Étape 6, FS01"]
    sup["Étape 8, SUPERVISION01"]
    siem["Étape 9, SIEM01"]

    inv --> all
    vars --> all
    base --> dc
    base --> fs
    base --> sup
    base --> siem
    samba --> dc
    dir --> dc
    pwd --> samba
    pwd --> sup
    pwd --> siem
    files --> fs
    cockpit --> host
    cockpit --> fs
```

| Rôle | Ce qu'il fait |
|---|---|
| `debian_base` | Mises à jour automatiques, SSH par clé, pare-feu local |
| `samba_dc` | Crée le domaine, son DNS, son heure et sa politique de mots de passe |
| `ad_directory` | Crée les OU, les comptes et les groupes |
| `ad_passwords` | Tire au hasard les secrets manquants (`Administrator`, Zabbix, Wazuh), sur le Mac |
| `file_server` | Joint FS01 au domaine, crée les partages et leurs droits |
| `cockpit` | Installe Cockpit, en écoute sur `127.0.0.1` seulement ; chaque machine choisit ses pages |
| `callback_plugins/proof.py` | Callback stdout activé par les tâches `<étape>:proof` : enregistre chaque commande exécutée, sa sortie et le verdict des assertions dans `report/preuves/` |

## Comment Ansible atteint les machines

Rien n'est exposé sur Internet, donc Ansible rebondit de machine en machine :

```mermaid
flowchart LR
    mac["Mac"]
    host["lab-vm-host"]
    ovs["VM ovs"]
    admin["FW01, ADMIN01<br/>zone ADMIN"]
    fw["À travers FW01"]
    others["DC01, FS01, SIEM01, SUPERVISION01<br/>CLIENT01 (règle F21)"]

    mac -- "IAP" --> host -- "réseau nat" --> ovs
    ovs --> admin
    ovs --> fw --> others
```

## Secrets

`secrets/` reçoit le mot de passe d'`Administrator`, créé au premier lancement de l'étape 5, les secrets de Zabbix (étape 8) et ceux de Wazuh (étape 9). Le dossier est ignoré par Git. Un fichier existant n'est jamais modifié. Mots de passe des autres comptes : [Mots de passe et accès](../../docs/labo/mots-de-passe.md).
