# TP3 : Ansible pour l'automatisation des tâches d'administration

Le front web Oreade (nginx derrière le cluster Pacemaker du TP2) est décrit en code Ansible, appliqué de façon idempotente, puis mis à jour de la 1.0 à la 1.1 en rolling update.

## Environnement

| Machine | IP | Rôle |
|---|---|---|
| `oreade-adm` | 192.168.56.10 | contrôleur Ansible (ansible-core 2.14.18) |
| `oreade-n1` | 192.168.56.11 | nœud web et nœud du cluster |
| `oreade-n2` | 192.168.56.12 | nœud web et nœud du cluster |
| VIP | 192.168.56.100 | gérée par Pacemaker (TP2) |

Connexion : utilisateur `ansible` sur n1 et n2, clé SSH ed25519 depuis adm, `sudo` sans mot de passe (choix de lab, imposé par l'énoncé).

## Contenu du rendu

| Livrable | Fichier |
|---|---|
| Dépôt Ansible (sans `.git`) | [tp3-oreade-infra.tgz](tp3-oreade-infra.tgz), copie lisible dans [oreade-infra/](oreade-infra/) |
| Inventaire et ping | [tp3-inventaire.txt](tp3-inventaire.txt) |
| Simulation et idempotence | [tp3-idempotence.txt](tp3-idempotence.txt) |
| Rolling update : log de la VIP | [logs/tp3-rolling.log](logs/tp3-rolling.log) |
| Rolling update : playbook et chiffres | [logs/tp3-rolling-playbook.log](logs/tp3-rolling-playbook.log), [tp3-rolling-resultats.md](tp3-rolling-resultats.md) |
| Réponses aux questions | [tp3-reponses.md](tp3-reponses.md) |
| Historique Git | [tp3-git-log.txt](tp3-git-log.txt) |
| Snapshots VirtualBox | `fin-TP3` sur les trois VM |

## Mission 1 : contrôleur et inventaire

Le compte `ansible` est créé sur n1 et n2 avec `sudo` sans mot de passe, la clé est distribuée par `ssh-copy-id`, puis l'inventaire déclare deux groupes (`web` et `cluster`, tous deux n1 et n2).

![ansible --version](captures/01-ansible-version.png)
![SSH et sudo sans mot de passe](captures/02-ssh-sans-mot-de-passe.png)
![ping](captures/03-ping.png)
![inventaire](captures/04-inventaire.png)
![crm_node](captures/05-crm-node.png)

## Mission 2 : le rôle `web` et l'idempotence

Le rôle installe nginx, dépose la page, la configuration du site et `worker_connections`, désactive le site par défaut et laisse nginx **désactivé dans systemd** (c'est Pacemaker qui le démarre). Le handler de rechargement ne s'exécute que si nginx tourne, donc jamais sur le nœud passif.

- `--check --diff` a relevé 3 écarts identiques sur n1 et n2 (ajouts du code, pas une divergence entre nœuds) : voir [tp3-reponses.md](tp3-reponses.md).
- Premier passage : 4 changements sur n1, 3 sur n2. **Second passage : `changed=0` sur les deux.**
- `systemctl is-enabled nginx` renvoie `disabled` sur les deux nœuds et le groupe `oreade_web` reste piloté par Pacemaker.

![idempotence, changed=0](captures/06-idempotence.png)

## Mission 3 : rolling update 1.0 vers 1.1

`rolling-update.yml` traite un nœud à la fois (`serial: 1`, `max_fail_percentage: 0`) : contrôle du quorum, `pcs node standby`, `crm_resource --wait`, déploiement du rôle, `unstandby`, nouvelle attente, test de `/health` par la VIP.

| Mesure | Résultat |
|---|---|
| Erreurs 5xx | **0** |
| Sondes sans réponse (`000`) | 19, en deux coupures de 5,7 s et 4,1 s |
| Sondes `200` | 220 |
| Playbook | `failed=0` sur n1 et n2 |
| État final | VIP en `X-App-Version: 1.1`, les deux nœuds en 1.1, aucun standby, aucune contrainte |

**Limite.** La coupure n'est pas nulle : environ 10 s au total, soit plus que les 2,5 s mesurées au TP2 pour un `standby` seul. Je n'ai pas investigué la cause. Avec un cluster actif/passif, une bascule coupe forcément un instant ; une coupure nulle demanderait deux nœuds actifs derrière un répartiteur de charge. Détails dans [tp3-rolling-resultats.md](tp3-rolling-resultats.md).

![récapitulatif du playbook](captures/07-rolling-recap.png)
![mesures](captures/08-mesures-rolling.png)
![version 1.1 et état du cluster](captures/09-version-1-1.png)

## Versionnement

Deux commits dans le dépôt Ansible : l'état de référence v1.0, puis la mise à jour 1.1.

![git log](captures/10-git-log.png)

## Non traité

Le bonus (ansible-vault et détection de dérive) n'a pas été réalisé.
