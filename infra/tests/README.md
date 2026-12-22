# Tests de recette transverses

Ce dossier exécute les tests de recette inter-machines du cahier de tests (flux réseau de la mission 3, contrôle d'accès annuaire de la mission 4, partages SMB 3 chiffrés et audit de la mission 5) et les contrôles d'idempotence / dérive IaC.

Il ne crée ni ne modifie durablement aucune VM : les comptes de test dont le mot de passe est encore à changer (`pwdLastSet = 0`) sont remis exactement dans cet état à la fin du playbook, et la règle temporaire `F21` est toujours refermée.

## Ce que fait le playbook (`recette.yml`)

Le playbook tourne en trois phases enchaînées par `mise run lab:test` (ou `lab:test-proof`) pour tester `F21` fermée puis ouverte :

```mermaid
flowchart LR
    p1["1. pre-f21<br/>F21 fermée"]
    open["firewall:open-f21"]
    p2["2. with-f21<br/>F21 ouverte"]
    close["firewall:close"]
    p3["3. post-f21<br/>F21 refermée"]

    p1 --> open --> p2 --> close --> p3
```

| Phase | Cibles | Tests couverts |
|---|---|---|
| `pre-f21` | `admin01`, `dc01`, `fs01`, `ovs`, `lab-vm-host` | Flux `M3 T9–T11`, `T13–T15`, `T19`, `T21–T24` ; `M4 T4` et `T6` ; `M5 T3–T7` (dont capture `tcpdump` SMB 3 sur OVS et `full_audit` sur FS01) |
| `with-f21` | `admin01`, `client01` | Flux `M3 T16` (`F21` ouverte), `M3 T1–T7` depuis `POSTES` |
| `post-f21` | `fw01` | Vérification de la fermeture de `F21` et présence des blocages dans `journalctl` (`M3 T20`) |

## Contrôles d'idempotence et de reconstruction (mesures 2 et 12)

- `mise run lab:idempotence-proof` vérifie l'absence de dérive OpenTofu (`tofu plan -detailed-exitcode`) sur `2-network` et `3-firewall`, puis relance `network.yml`, `firewall.yml`, `dc.yml` (`M4 T3`) et `files.yml` (`M5 T2`) en exigeant `changed=0` et `failed=0`.
- `mise run firewall:rebuild-proof` teste en conditions réelles la remise en service complète de FW01 (`tofu apply -replace`, reconfiguration Ansible + agent Zabbix, vérification complète et mesure du temps de reprise).

## Lancer

```bash
mise run lab:test                # Exécute les trois phases de recette
mise run lab:test-proof          # Exécute et enregistre report/preuves/recette-verify.txt
mise run lab:idempotence-proof   # Vérifie dérive = 0 et changed = 0 (report/preuves/idempotence-verify.txt)
mise run firewall:rebuild-proof  # Reconstruction complète de FW01 et mesure du RTO
```
