# TP2 : la directive `two_node: 1`

## Ce qu'elle fait au calcul du quorum
Corosync (module `votequorum`) donne une voix à chaque nœud. Le quorum est normalement la majorité des voix attendues : avec 2 nœuds, `2 / 2 + 1 = 2`. Il faut donc que les deux nœuds se voient, et si l'un tombe, l'autre perd le quorum et arrête ses ressources.

`two_node: 1` ramène le quorum à **1 voix** : chaque nœud est seul « majoritaire ». Elle active aussi `wait_for_all`, qui exige que les deux nœuds se soient vus au moins une fois au démarrage avant d'obtenir le quorum.

## Pourquoi elle est nécessaire
Sans elle, la panne d'un des deux nœuds ferait perdre le quorum au survivant, qui s'arrêterait lui aussi : aucune haute disponibilité à deux nœuds.

## Pourquoi elle est dangereuse
Si le lien entre les nœuds est coupé alors que les deux fonctionnent, **chacun garde le quorum** et se croit seul : les deux démarrent la VIP et nginx. C'est le split-brain. Sans fencing (`stonith-enabled=false`) rien n'oblige un nœud à s'éteindre. `wait_for_all` ne protège que le démarrage, pas une coupure en cours de route.

## Remède
Un troisième vote (un qdevice) ou un fencing réel, ce qu'on ne fait pas en lab VirtualBox.
