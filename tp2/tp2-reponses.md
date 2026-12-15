# TP2 : réponses aux questions

## Mission 1.3 : `two_node: 1`
Voir [tp2-two-node.md](tp2-two-node.md).

## Mission 2.4 : quelle exigence du TP1 chaque élément satisfait-il ?

| Élément | Exigence du tableau de limites du TP1 | Comment |
|---|---|---|
| Le groupe `oreade_web` | « Rien ne garantit l'ordre VIP après service » | La VIP et nginx démarrent dans l'ordre de déclaration, s'arrêtent dans l'ordre inverse et restent sur le même nœud. |
| `resource-stickiness=100` | « La préemption fait basculer le service inutilement » | Le service reste sur le nœud où il tourne, même quand un nœud préféré revient. |
| `migration-threshold=2` (avec `failure-timeout=120s`) | « Aucun compteur d'échec, aucune politique de retentative » | Pacemaker compte les échecs de nginx : il redémarre sur place au premier, et déplace le groupe au deuxième. Le compteur expire après 120 s. |

Les deux autres exigences du TP1 ne sont que partiellement couvertes : le quorum (`two_node: 1` et `no-quorum-policy=ignore` laissent le split-brain possible sans fencing) et la réplication de l'état applicatif (rien n'est répliqué dans ce TP).

## Mission 3.1 : pourquoi `move-with-constraint` et `ban` exigent un `clear`
`move-with-constraint` (comme `ban`) ne fait pas qu'une action ponctuelle : il crée une **contrainte de localisation permanente** dans la configuration. Nous l'avons observée : `Node: n1 (score:INFINITY) (id:cli-prefer-oreade_web)`.

Si on oublie `pcs resource clear` :
- avec `move-with-constraint`, le groupe est attiré par n1 avec un score infini : il y retournera toujours dès que n1 est disponible, comme la préemption VRRP du TP1, et la `resource-stickiness=100` ne pèse plus rien ;
- avec `ban`, le nœud visé est interdit au groupe : il ne pourra plus jamais y basculer, et on perd la redondance sans que `pcs status` le signale ;
- la contrainte survit aux redémarrages et masque le vrai comportement du cluster, ce qui rend les pannes suivantes incompréhensibles.

On le vérifie avec `pcs constraint --full` avant et après `clear` : la contrainte `cli-prefer-oreade_web` apparaît puis disparaît.
