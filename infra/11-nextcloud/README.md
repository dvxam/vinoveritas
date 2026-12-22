# Étape 11 — L'accès externe (PORTAIL01 et NEXTCLOUD01)

Crée et configure la DMZ (VLAN 60) : `PORTAIL01` (nginx), seule machine joignable de l'extérieur, et `NEXTCLOUD01` (Nextcloud 34), qui donne aux commerciaux itinérants leurs partages de `FS01`, en lecture seule, avec leur compte du domaine et un code TOTP.

**Documentation complète et schémas** : [docs/labo/etape-11-nextcloud.md](../../docs/labo/etape-11-nextcloud.md) · [lire en ligne](https://dvxam.github.io/vinoveritas/labo/etape-11-nextcloud/)

## Contenu du dossier

| Emplacement | Rôle |
|---|---|
| `tofu/nextcloud.tf` | VM `portail01` (`10.50.60.10`) et `nextcloud01` (`10.50.60.20`), module `debian_vm` |
| `ansible/nextcloud.yml` | Compte d'annuaire sur DC01, puis NEXTCLOUD01, puis le portail, contrôles et parcours d'un visiteur |
| `ansible/roles/nextcloud/` | Apache, PostgreSQL, Redis, Nextcloud, LDAPS, partages SMB et `verify.yml` |
| `ansible/roles/portal/` | nginx : TLS, limitation des essais de connexion et `verify.yml` |
| `ansible/roles/dmz_clock/` | Heure prise sur FW01 (codes TOTP) |

## Commandes

```bash
mise run up nextcloud        # OpenTofu, Ansible, contrôles et preuve
mise run nextcloud:agents    # Agents Zabbix et Wazuh des deux machines
mise run nextcloud:test-proof # Parcours d'un visiteur depuis le WAN, et preuve
mise run nextcloud:web       # Accès « depuis Internet » : https://localhost:8445
mise run nextcloud:android   # Donne ce même accès à l'émulateur Android du Mac
```

Sur un labo déjà déployé, mettre d'abord à jour OVS et FW01 : voir la documentation.
