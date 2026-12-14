# TP1 : limites de la redondance keepalived

| Limite constatée | Preuve obtenue (commande/observation) | Exigence pour le TP2 |
|---|---|---|
| L'état applicatif n'est pas répliqué | Test A : le fichier disparaît de `/uploads/` après bascule ([capture 06](captures/06-upload-perdu.png)) | Stockage répliqué ou partagé (ex. DRBD) |
| Rien ne garantit l'ordre « VIP après service » | Test B : VIP présente alors qu'aucun nginx ne tourne ([capture 07](captures/07-vip-sans-service.png)) | Contraintes d'ordre et de colocation entre service et VIP |
| Aucun quorum : lien coupé → deux maîtres | Test C : VIP présente sur n1 et n2 en même temps, annonces VRRP bloquées par `nft` sur n2 (captures [08 n1](captures/08-deux-maitres-n1.png) et [08 n2](captures/08-deux-maitres-n2.png)) | Quorum (3 nœuds ou arbitre) et fencing (STONITH) |
| La préemption fait basculer inutilement | Au redémarrage de n1, la VIP quitte n2 (`journalctl -u keepalived`, [capture 09](captures/09-preemption.png)) | Affinité de la ressource (`resource-stickiness`) |
| Aucun compteur d'échec ni retentative | Test D : nginx reste arrêté, personne ne le relance ([capture 07](captures/07-vip-sans-service.png)) | `migration-threshold`, `failure-timeout`, supervision et redémarrage des ressources |

