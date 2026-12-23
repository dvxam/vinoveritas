# Étape 12 — L'assistant local (IA01)

Crée et configure `IA01` (VLAN 20) : une page de chat (Open WebUI) et un petit modèle de langue (Ollama) qui répond à partir des documents que chacun a le droit de lire, sans rien envoyer sur Internet.

**Documentation complète et schémas** : [docs/labo/etape-12-ia.md](../../docs/labo/etape-12-ia.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-12-ia/)

## Contenu du dossier

| Emplacement | Rôle |
|---|---|
| `tofu/ia.tf` | VM `ia01` (`10.50.20.50`), module `debian_vm`, disque de données et TPM virtuel |
| `ansible/ia.yml` | Compte `svc-ia` sur DC01, puis IA01, contrôles et questions de test |
| `../ansible/roles/data_encryption/` | Volume LUKS2 des données de l'assistant (rôle partagé avec FS01) |
| `ansible/roles/ollama/` | Modèles et service Ollama (Podman), sur `127.0.0.1`, et `verify.yml` |
| `ansible/roles/open_webui/` | Page de chat, connexion LDAPS, nginx, compte d'annuaire et `verify.yml` |
| `ansible/roles/file_index/` | Montage SMB en lecture seule, script `ia-index` (une base par partage, droits de la matrice) et sa minuterie, `verify.yml` |

## Commandes

```bash
mise run up ia           # OpenTofu, Ansible, contrôles et preuve
mise run ia:agents       # Agents Zabbix et Wazuh
mise run ia:test-proof   # Ce que chaque service peut demander, et preuve
mise run ia:web          # Accès depuis le Mac : https://localhost:8446
```

Sur un labo déjà déployé, mettre d'abord à jour OVS, FW01, DC01 et FS01 : voir la documentation.
