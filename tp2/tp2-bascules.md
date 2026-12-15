# TP2 : les trois bascules et leur coût

Chaque ligne du log correspond à environ 0,5 s.

| Scénario | RTO mesuré | Mécanisme de détection | Visible du client ? |
|---|---|---|---|
| 3.1 standby | 5 sondes en échec, environ 2,5 s (14:54:49.4 → 14:54:52.0) | aucun : décision de l'administrateur, Pacemaker arrête le groupe sur n1 puis le démarre sur n2 | oui, brièvement |
| 3.1 move | 6 sondes en échec, environ 3 s (14:56:45.4 → 14:56:48.4) | aucun : décision de l'administrateur, Pacemaker arrête le groupe sur n2 puis le démarre sur n1 | oui, brièvement |
| 3.2 1er kill | 34 sondes en échec, environ 17 s (14:58:35.5 → 14:58:52.7) | le `monitor` de nginx (toutes les 15 s) constate `not running` à 14:58:49, puis nginx redémarre sur place sur n1 (failcount 1) | oui |
| 3.2 2e kill | 16 sondes en échec, environ 8 s (14:59:35.0 → 14:59:43.2) | le `monitor` détecte la panne (14:59:39), le failcount atteint 2 = `migration-threshold`, le groupe est déplacé sur n2 | oui |
| 3.3 poweroff | 13 sondes en échec, environ 6 s (15:02:55.8 → 15:03:02.0) | perte du jeton Corosync : `token timed out (3000ms)` puis 3600 ms de consensus, soit n2 déclaré `lost` à 15:03:01 ; Pacemaker redémarre alors le groupe sur n1 | oui |

Logs : `logs/tp2-standby.log` (puis les quatre autres).
