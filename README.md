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

## Conclusion
La VIP masque la panne d'un serveur en quelques secondes, mais elle ne réplique pas les données, n'a pas de quorum et ne relance pas le service. Ces points forment le cahier des charges du cluster du TP2.
