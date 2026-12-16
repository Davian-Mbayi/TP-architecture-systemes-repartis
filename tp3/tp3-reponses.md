# TP3 : réponses aux questions

## Mission 2.2 : lignes de différence trouvées par `--check --diff` sur n2

Le diff simulé relève trois écarts sur n2, les mêmes que sur n1 :

| Fichier | Ligne ajoutée par le code |
|---|---|
| `/var/www/oreade/index.html` | `<p>Deploye par Ansible</p>` |
| `/etc/nginx/sites-available/oreade` | `# Fichier gere par Ansible - toute modification locale sera ecrasee` |
| `/etc/nginx/sites-available/oreade` | `add_header X-App-Version "1.0" always;` |

Aucune des trois n'est une divergence entre n1 et n2 : ce sont des ajouts du code par rapport à ce qui avait été posé à la main au TP1. Dans notre lab, n1 et n2 étaient donc déjà identiques. Le `--check --diff` a surtout servi à voir exactement ce que le code allait modifier **avant** de l'appliquer.

## Mission 3.3

**Qu'apporte `serial: 1` que `max_fail_percentage: 0` n'apporte pas, et inversement ?**

- `serial: 1` limite le nombre de nœuds traités **en même temps** : un seul nœud est mis en standby, l'autre continue de servir. Sans lui, le playbook s'exécuterait sur n1 et n2 en parallèle, les deux seraient en standby ensemble et le service serait coupé pendant toute la mise à jour. Mais `serial` ne dit pas ce qu'on fait quand une étape échoue.
- `max_fail_percentage: 0` fixe la **tolérance aux échecs** : dès qu'un seul nœud échoue, le déploiement s'arrête et le nœud suivant n'est pas touché. Sans `serial`, il s'appliquerait à tous les nœuds à la fois : il arrêterait le déploiement, mais seulement après que tout le monde a déjà été touché, donc trop tard.
- Les deux se complètent : `serial` limite l'étendue du risque, `max_fail_percentage` coupe la progression au premier problème.

**Que se passerait-il sans `crm_resource --wait` ?**

`pcs node standby` et `pcs node unstandby` rendent la main tout de suite, alors que Pacemaker est encore en train de déplacer les ressources. Sans attente :
- la vérification « nginx ne tourne plus sur ce nœud » pourrait être faite trop tôt et échouer à tort, ou réussir sur un état intermédiaire ;
- le rechargement de nginx pourrait toucher un service en cours de déplacement ;
- surtout, après `unstandby` de n1, le playbook passerait au nœud suivant avant que le cluster soit stable : n2 pourrait être mis en standby alors que le groupe n'a pas fini de se réinstaller, ce qui coupe le service plus longtemps ou le laisse sans nœud disponible.
