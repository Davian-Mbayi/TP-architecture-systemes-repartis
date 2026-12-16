# TP3 : résultats du rolling update 1.0 vers 1.1

Log brut du moniteur de VIP : [logs/tp3-rolling.log](logs/tp3-rolling.log). Sortie du playbook : [logs/tp3-rolling-playbook.log](logs/tp3-rolling-playbook.log).

## Comptages

| Mesure | Valeur |
|---|---|
| Lignes `000` (pas de réponse) | 19 |
| Lignes `50x` (erreurs serveur) | **0** |
| Lignes `200` | 220 |
| Récapitulatif du playbook | `failed=0` sur n1 et n2 |

## Les deux coupures

| Bascule | Début | Fin | Durée |
|---|---|---|---|
| 1. n1 en standby, le groupe passe sur n2 | 11:33:22.6 | 11:33:28.3 | environ 5,7 s |
| 2. n2 en standby, le groupe revient sur n1 | 11:34:23.7 | 11:34:27.8 | environ 4,1 s |

Total : environ 10 s, soit 19 sondes en échec, en deux interruptions.

## Observations
- Aucune erreur 5xx : les clients ne reçoivent jamais de page d'erreur, seulement une absence de réponse pendant la bascule.
- La coupure n'est **pas nulle** : l'objectif « zéro coupure » n'est pas atteint. Chaque bascule dure 4 à 6 s, plus que les environ 2,5 s mesurées au TP2 pour un `standby` seul ; la cause n'a pas été investiguée.
- Ces coupures sont inévitables avec un cluster actif/passif : le service tourne sur un seul nœud à la fois, il faut donc l'arrêter sur l'un et le démarrer sur l'autre. Une coupure nulle demanderait un service actif sur les deux nœuds, derrière un répartiteur de charge.
- Après la mise à jour, le groupe n'est pas revenu sur le nœud d'origine entre les deux bascules (stickiness), et aucune contrainte ne reste (`pcs constraint --full` vide).

## État final
- `X-App-Version: 1.1` renvoyé par la VIP.
- `version 1.1` dans `index.html` sur n1 et n2.
- `pcs status nodes` : `Online: n1 n2`, aucun nœud en standby.
