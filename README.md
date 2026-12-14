# TP1 : redondance des services sur plusieurs serveurs

Module Architecture de systèmes répartis, BTC2.

## Objectif
OréadeTrack tournait sur un seul serveur. Le but est de le dupliquer sur deux nœuds et de publier une adresse IP flottante (VIP) avec keepalived (VRRP), puis de mesurer les coupures et d'identifier les limites.

## Environnement

| VM | Rôle | Adresse |
|---|---|---|
| adm | tests et mesures | 192.168.56.10 |
| n1 | serveur maître (priorité 150) | 192.168.56.11 |
| n2 | serveur de secours (priorité 100) | 192.168.56.12 |
| VIP | adresse publiée (www.oreade.lab) | 192.168.56.100 |

VirtualBox, Debian 12, réseau privé hôte. Les VM ont été créées avec [creer-vms.ps1](creer-vms.ps1).

## Mission 1 : dupliquer le service
nginx sert sur chaque nœud une page identifiant le serveur, `/health` et `/uploads/`.
Sorties : [tp1-mission1.txt](tp1-mission1.txt).

![Réponses des deux nœuds](captures/01-mission1.png)

Un client configuré sur n1 n'est pas protégé par n2 : son adresse de publication est celle de n1, et rien ne le redirige si n1 tombe.

## Mission 2 : adresse flottante
Configurations : [keepalived-n1.conf](keepalived-n1.conf) et [keepalived-n2.conf](keepalived-n2.conf). Elles ne diffèrent que par `router_id`, `state` et `priority`.
Sorties : [tp1-vip.txt](tp1-vip.txt).

| Directive | Rôle |
|---|---|
| `vrrp_script` / `track_script` | interroge `/health` toutes les 2 s et lie la priorité à l'état du service |
| `fall 2` / `rise 2` | 2 échecs pour déclarer la panne, 2 succès pour revenir |
| `weight -60` | retire 60 points de priorité en cas de panne |
| `virtual_router_id 51` | identifie le groupe VRRP, commun aux deux nœuds |
| `priority` | le nœud le plus élevé porte la VIP |
| `advert_int 1` | une annonce par seconde |
| `authentication` | mot de passe commun au groupe (valeur de l'énoncé) |

![n1 porte la VIP](captures/02-vip-n1.png)
![n2 ne porte pas la VIP](captures/02-vip-n2.png)
![Page servie par la VIP dans le navigateur](captures/03-navigateur.png)

## Mission 3 : bascule et mesures
Détails : [tp1-rto.md](tp1-rto.md).

| Scénario | Sondes en échec | Coupure |
|---|---|---|
| Arrêt de nginx sur n1 | 14 | environ 7 s |
| Coupure de courant de n1 | 6 | environ 3 s |

La panne brutale est détectée par l'absence d'annonces VRRP (environ 3,6 s). L'arrêt de nginx demande d'abord deux échecs de la sonde avant l'élection, d'où une coupure plus longue. Les deux restent sous les 10 s exigées.

![Bascule après arrêt de nginx](captures/04-bascule-service.png)
![Bascule après coupure de courant](captures/05-bascule-serveur.png)

## Limites
Tableau complet : [tp1-limites.md](tp1-limites.md).

![Fichier perdu après bascule](captures/06-upload-perdu.png)
![VIP sans service](captures/07-vip-sans-service.png)
![n1 porte la VIP pendant la coupure VRRP](captures/08-deux-maitres-n1.png)
![n2 la porte aussi](captures/08-deux-maitres-n2.png)

La préemption est visible dans le journal de n2 : devenu maître, il redevient `BACKUP` dès que n1 (150 contre 100) réapparaît, alors qu'il assurait le service.

![Préemption vue depuis n2](captures/09-preemption.png)

## Réponses aux questions du TP

**Mission 1. Un client configuré sur n1 est-il protégé par l'existence de n2 ?**
Non : son adresse de publication est celle de n1, donc si n1 tombe, rien ne le redirige vers n2.

**Mission 3.1. Quel élément a fait perdre la VIP à n1 ?**
Le `vrrp_script chk_oreade`, suivi par `track_script` : après deux échecs de `/health`, `weight -60` abaisse la priorité de n1.

**Pourquoi 90 est-il insuffisant, et que se passerait-il avec `weight -20` ?**
150 − 60 = 90 est inférieur à la priorité de n2 (100), qui devient maître. Avec -20, n1 resterait à 130 : il garderait la VIP alors que nginx est arrêté, et le service serait coupé.

**Mission 3.2. Pourquoi les deux coupures n'ont-elles pas la même durée ?**
Avec nginx arrêté (environ 7 s), la sonde doit d'abord échouer deux fois (`interval 2`, `fall 2`) avant l'élection. Courant coupé (environ 3 s), seule compte l'absence d'annonces VRRP, soit environ `advert_int × 3`.

**Quel problème pose le retour de n1, et quelle est la contre-mesure ?**
La préemption : n1 reprend la VIP, ce qui provoque un second basculement inutile. La contre-mesure est `nopreempt`, avec `state BACKUP` sur les deux nœuds.

**Bonus (non exécuté, réponse théorique). Qu'apporte la répartition, et quel point unique de défaillance introduit-elle ?**
Elle fait travailler les deux nœuds à la fois. Le répartiteur sur adm devient le point unique de défaillance.

## Directives de configuration

### nginx
| Directive | Rôle |
|---|---|
| `listen 80 default_server` | écoute sur le port 80 et sert de site par défaut |
| `server_name _` | n'impose aucun nom d'hôte particulier |
| `root` / `index` | dossier des fichiers et page d'accueil |
| `add_header X-Served-By $hostname always` | indique dans la réponse quel nœud a servi |
| `location /health` | point de santé qui répond `200 ok` (`return`, `default_type text/plain`) |
| `access_log off` | n'enregistre pas les sondes dans les journaux |
| `location /uploads/` avec `autoindex on` | affiche la liste des fichiers déposés |

### keepalived (compléments au tableau de la mission 2)
| Directive | Rôle |
|---|---|
| `enable_script_security` / `script_user root` | exécute la sonde avec un utilisateur défini et refuse un script modifiable par un non-root |
| `router_id` | nom du nœud dans les journaux |
| `script` | chemin de la sonde |
| `interval 2` / `timeout 3` | fréquence de la sonde et durée maximale d'un essai |
| `state` | rôle au démarrage (`MASTER` ou `BACKUP`) |
| `interface enp0s8` | carte réseau qui échange les annonces |
| `virtual_ipaddress` | la VIP ajoutée à la carte du maître |

## Conclusion
La VIP masque la panne d'un serveur en quelques secondes, mais elle ne réplique pas les données, n'a pas de quorum et ne relance pas le service. Ces points forment le cahier des charges du cluster du TP2.
