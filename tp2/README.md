# TP2 : cluster de haute disponibilité Pacemaker/Corosync

Module Architecture de systèmes répartis, BTC2. Suite du [TP1](../README.md).

## Objectif
Remplacer la VIP keepalived par un cluster Corosync/Pacemaker à deux nœuds (n1, n2) : appartenance et quorum avec Corosync, gestion ordonnée de la VIP et de nginx avec Pacemaker, puis trois types de bascule mesurés.

## Environnement

| VM | Rôle | Adresse |
|---|---|---|
| n1, n2 | nœuds du cluster `oreade-ha` | 192.168.56.11, .12 |
| adm | client de test | 192.168.56.10 |
| VIP | ressource `oreade_vip` | 192.168.56.100 |

Pacemaker 2.1.5, Corosync 3.1.7, pcs 0.11.5, Debian 12.

## Préparation : désactiver keepalived
Le TP exige keepalived désactivé sur les deux nœuds. Voir l'incident plus bas.

![keepalived désactivé sur n1](captures/07-keepalived-n1-desactive.png)
![keepalived désactivé sur n2](captures/08-keepalived-n2-desactive.png)

## Mission 1 : construire le cluster
Sorties : [tp2-cluster.txt](tp2-cluster.txt). Explication de `two_node: 1` : [tp2-two-node.md](tp2-two-node.md).

![Création du cluster](captures/01-creation-cluster.png)
![Cluster avec quorum](captures/02-pcs-status.png)
![Membres Corosync](captures/03-pcs-status-corosync.png)
![Lien knet](captures/04-corosync-cfgtool.png)
![Nœuds membres](captures/05-crm-node.png)
![Directive two_node](captures/06-corosync-conf-quorum.png)

## Mission 2 : les ressources
Configuration : [tp2-ressources.txt](tp2-ressources.txt).

| Commande | Rôle |
|---|---|
| `systemctl disable --now nginx` | nginx n'est plus démarré par systemd, seul Pacemaker le pilote |
| `stonith-enabled=false` | pas de fencing (choix de lab, interdit en production) |
| `no-quorum-policy=ignore` | un nœud seul continue de travailler (nécessaire à deux nœuds sans fencing) |
| `resource-stickiness=100` | le service reste où il est |
| `oreade_vip` (`ocf:heartbeat:IPaddr2`) | porte l'adresse 192.168.56.100 sur `enp0s8`, contrôlée toutes les 10 s |
| `oreade_nginx` (`systemd:nginx`) | contrôlé toutes les 15 s, démarrage et arrêt limités à 60 s |
| `--group oreade_web` | ordre VIP puis nginx, arrêt inverse, même nœud |
| `migration-threshold=2`, `failure-timeout=120s` | deux échecs déplacent le groupe, le compteur expire après 2 min |

![Validation sur n1](captures/12-validation-n1.png)
![Validation sur n2](captures/13-validation-n2.png)
![Réponse de la VIP](captures/14-curl-vip.png)

## Mission 3 : les trois bascules
Tableau et explications : [tp2-bascules.md](tp2-bascules.md). Logs : [logs](logs).

| Scénario | Coupure |
|---|---|
| standby | environ 2,5 s |
| move | environ 3 s |
| 1er kill nginx | environ 17 s |
| 2e kill nginx | environ 8 s |
| coupure de courant | environ 6 s |

Le premier kill est le plus long : nginx est redémarré sur place, mais la panne n'est constatée qu'au prochain contrôle (toutes les 15 s). Pour la coupure de courant, Corosync met environ 3 s à déclarer le jeton perdu, puis 3,6 s de consensus.

![Contrainte créée par move puis supprimée](captures/09-contrainte-move.png)
![Premier échec de nginx](captures/10-failcount-1.png)
![Deuxième échec : le groupe change de nœud](captures/11-failcount-2-bascule.png)
![Journal de la coupure de courant](captures/15-journal-poweroff.png)

Extrait complet du journal : [tp2-journal-3.3.txt](tp2-journal-3.3.txt). Après le redémarrage de n2, le service est resté sur n1 : c'est la `resource-stickiness`, à l'inverse de la préemption VRRP du TP1.

## Réponses aux questions
Voir [tp2-reponses.md](tp2-reponses.md) : exigences du TP1 satisfaites par le groupe, la stickiness et `migration-threshold`, et pourquoi un `move` doit être suivi d'un `clear`.

## Incident rencontré : keepalived resté actif sur n2
Une première mesure du standby a donné 85 échecs, dont certains avant l'action. L'analyse a montré que `192.168.56.100` était portée à la fois par n1 (Pacemaker) et par n2 (keepalived resté `active` et `enabled`, la préparation n'ayant pas été faite sur n2). adm joignait n2, où nginx était arrêté, d'où « connexion refusée ».

La signature était visible dans `ip addr` : la VIP de keepalived n'a pas de `brd`, celle d'IPaddr2 en a un. Correction : `systemctl disable --now keepalived` sur n2 et suppression de l'adresse résiduelle, puis les mesures ont été refaites. Un premier essai de standby avait aussi été écarté (`unstandby` lancé avant la fin de la bascule).

## Ce qui manque pour la production
- **Fencing (STONITH)** : sans lui, un nœud injoignable n'est pas garanti arrêté, comme le dit le journal (« Stonith/shutdown of node n2 was not expected »).
- **Quorum** : `two_node: 1` et `no-quorum-policy=ignore` exposent au split-brain ; un troisième vote (qdevice) est nécessaire.
- **État applicatif** : le dossier `/uploads` n'est toujours pas répliqué (limite du TP1 non traitée ici) ; il faut un stockage répliqué ou partagé.
- **Second lien Corosync** : un seul lien réseau (`enp0s8`) porte les messages du cluster.
- **Contrôles plus fréquents** : `monitor interval=15s` coûte jusqu'à 15 s de détection.
- **Supervision et alertes**, et tests de bascule réguliers.

## Mission bonus
Non réalisée.
