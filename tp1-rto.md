# TP1 : mesures d'indisponibilité

| Scénario | Sondes en échec | Durée (× 0,5 s) |
|---|---|---|
| 3.1 Arrêt de nginx | 14 | environ 7 s (horodatages : 12:37:30.113 → 12:37:37.239, soit 7,1 s) |
| 3.2 Coupure de courant | 6 | environ 3 s (6 × 0,5 s ; entre les deux `200` qui encadrent la coupure : 3,6 s) |

## 3.1 Panne de service
Le `vrrp_script chk_oreade`, suivi par `track_script`, interroge `/health` toutes les 2 s. Après 2 échecs (`fall 2`), `weight -60` abaisse la priorité de n1 de 150 à 90. 90 est inférieur à 100 : n2 devient maître et prend la VIP.

Avec `weight -20`, n1 serait à 130, toujours supérieur à 100 : il garderait la VIP avec un nginx arrêté, et le service resterait coupé.

Délai attendu : détection (2 à 4 s), puis élection VRRP (jusqu'à environ 4 s).

## 3.2 Panne brutale
n1 éteint n'envoie plus d'annonces. n2 le déclare mort après `3 × advert_int + (256 − 100) / 256`, soit environ 3,6 s, puis prend la VIP. Aucun script n'intervient.

## Comparaison
En 3.1, le serveur vit encore : il faut d'abord que le script détecte la panne (`interval × fall`) avant que l'élection commence. En 3.2, seule l'expiration des annonces compte.

Les mesures le confirment : la panne brutale (environ 3 s) est plus courte que l'arrêt de nginx (environ 7 s), car l'écart correspond au temps de détection par le script, au plus `interval 2 × fall 2 = 4 s`.

## Retour de n1 : préemption
Au redémarrage, n1 (150) reprend la VIP à n2 (100) : c'est un second basculement inutile. La contre-mesure est `nopreempt`. Elle exige `state BACKUP` sur les deux nœuds (elle est sans effet avec `state MASTER`).

## Bonus : répartition de charge
*Mission facultative non exécutée : réponse théorique.*

La répartition fait travailler les deux nœuds à la fois (plus de capacité) et écarte un nœud en échec requête par requête. Le répartiteur sur adm devient le nouveau point unique de défaillance : si adm tombe, le service sur le port 8080 est inaccessible, même avec n1 et n2 en bon état.
