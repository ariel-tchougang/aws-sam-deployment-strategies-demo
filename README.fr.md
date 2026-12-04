# Quick demo : des releases Lambda sans risque avec SAM et CodeDeploy (15 à 25 min)

*English version: [README.md](README.md)*

![SAM Deployment Strategies Demo](images/sam-deployment-strategies.png)

**L'histoire :** votre équipe gère une API en production, et une nouvelle release est prête. Si vous l'envoyez à tous les utilisateurs d'un coup et qu'elle est cassée, tout le monde voit le problème en même temps. Il faut alors un autre déploiement pour réparer. Avec SAM et CodeDeploy, quelques lignes dans le template changent tout :

- un test vérifie la nouvelle release avant qu'elle reçoive du trafic ;
- la release reçoit ensuite une part du trafic qui grandit ;
- si quelque chose se passe mal, CodeDeploy revient tout seul à la release précédente.

L'API est un petit service de « fortune ». `GET /fortune` répond avec un message et la release qui a répondu :

```json
{"version": "v1", "msg": "v1 online", "executedVersion": "1", "deployment_strategy": "AllAtOnce"}
```

## Comment ça marche

| Élément de [template.yaml](template.yaml) | Rôle |
|---|---|
| `AutoPublishAlias: live` | Chaque release publie une nouvelle version Lambda. L'API appelle toujours l'alias `live`, jamais une version |
| `AutoPublishCodeSha256: !Ref ReleaseName` | Un nouveau nom de release suffit pour publier une nouvelle version : pas besoin de modifier le code |
| `DeploymentPreference` | CodeDeploy déplace l'alias de l'ancienne version vers la nouvelle, selon la stratégie choisie |
| `Hooks` (PreTraffic, PostTraffic) | Une fonction qui teste la release avant et après le déplacement. Si elle dit non, CodeDeploy revient en arrière |
| `Alarms` | Si l'alias signale une erreur pendant le déplacement, CodeDeploy revient en arrière |

| Stratégie | Ce qu'elle fait | Durée |
|---|---|---|
| `AllAtOnce` | 100 % du trafic bascule d'un coup | Environ 1 min |
| `Canary10Percent5Minutes` | 10 % pendant 5 minutes, puis 100 % | Environ 7 min |
| `Linear10PercentEvery1Minute` | 10 % de plus chaque minute | Environ 12 min |

## Fichiers

| Fichier | Rôle |
|---|---|
| [template.yaml](template.yaml) | L'API, la fonction et son alias, la politique de release, le hook de test, l'alarme et un dashboard |
| [src/app.py](src/app.py) | L'API : répond avec son nom de release |
| [src/hook.py](src/hook.py) | Le hook de test. Il réussit, ou il échoue exprès quand `FailHook` vaut `true` |
| `scripts/deploy.*` | Déploie une release, avec une stratégie |
| `scripts/traffic-watch.*` | Appelle l'API sans arrêt et montre quelle release a répondu |
| `scripts/trigger-alarm.*` | Force l'alarme d'erreurs à `ALARM` pendant un déploiement (étape 4) |
| `scripts/cleanup.*` | Supprime tout |

## Avant le cours

Il vous faut l'**AWS CLI** et la **SAM CLI**. Pas besoin de Python sur votre PC : les fonctions n'utilisent que l'AWS SDK, que Lambda fournit déjà.

En PowerShell :

```powershell
cd C:\temp\aws-demos\aws-sam-deployment-strategies-demo\scripts
aws sts get-caller-identity                         # le bon compte ?
.\deploy.ps1 -Release v1 -Strategy AllAtOnce        # environ 3 minutes
```

Le premier déploiement crée la stack, et l'alias pointe directement sur la version 1 : il n'y a pas d'ancienne version d'où déplacer le trafic.

**Git Bash, Linux ou CloudShell :** dans le même dossier, utilisez `bash deploy.sh --release v1 --strategy AllAtOnce`. Chaque script a les mêmes options en bash, écrites `--release`, `--strategy`, `--fail-hook`, etc.

- **Une autre région :** ajoutez `-Region eu-west-3` (ou `--region eu-west-3`) à **chaque** script. Par défaut : eu-central-1.
- **Un profil AWS :** ajoutez `-AwsProfile mon-profil` (ou `--profile mon-profil`).
- **PowerShell refuse les scripts :** lancez d'abord `Set-ExecutionPolicy -Scope Process Bypass`.
- **Vous avez déjà donné cette démo :** la stack est sans doute en v2. Remettez la v1 : `.\deploy.ps1 -Release v1 -Strategy AllAtOnce` (environ 2 minutes).

Ouvrez ces onglets :

- Lambda > la fonction `sam-deploy-strategies-demo-FortuneFunction-...` > **Aliases** > `live` ;
- CodeDeploy > **Deployments** ;
- CloudWatch > le dashboard (lien dans la sortie `DashboardUrl`) ;
- CloudFormation > la stack `sam-deploy-strategies-demo` > **Events**.

Gardez deux terminaux ouverts dans le dossier `scripts` : un pour déployer, un pour observer le trafic. L'étape 4 en demande un troisième, car le terminal de déploiement attend la fin du déploiement.

## Étapes

Choisissez votre parcours :

| Parcours | Étapes | Durée |
|---|---|---|
| Test, puis release progressive | 1, 2, 3 | 20 min |
| Test, puis alarme | 1, 2, 4 | 15 min |
| Tout | 1, 2, 3 (avec Canary), 4 | 25 min |

### 1. Le dispositif (3 min)

1. Montrez [template.yaml](template.yaml) : `AutoPublishAlias`, puis `DeploymentPreference`.
   💬 *Toute la politique de release tient en quelques lignes : comment déplacer le trafic, quoi tester, quoi surveiller.*
2. Console Lambda, alias `live` : il pointe sur la version 1, avec 100 % du trafic.
3. Dans le deuxième terminal :
   ```powershell
   .\traffic-watch.ps1
   ```
   Une ligne toutes les quelques secondes : `v1 100%`. Laissez-le tourner jusqu'à la fin.

💬 *Les utilisateurs appellent l'alias, jamais une version. Livrer une release, c'est déplacer l'alias.*

### 2. Une release qui échoue à son test (4 min)

**Pas besoin de modifier `src/app.py` avant** (l'ancien scénario le demandait). C'est le nouveau nom de release qui fait publier à SAM une nouvelle version Lambda (`AutoPublishCodeSha256: !Ref ReleaseName`). La release v2 répond `"version": "v2"`, et son message cite la v2.

```powershell
.\deploy.ps1 -Release v2 -Strategy Canary10Percent5Minutes -FailHook
```

**L'effet recherché :** avec `-FailHook`, le hook de test « teste » la release v2 pendant 30 secondes, puis la refuse. C'est voulu : un vrai hook appellerait la nouvelle version et vérifierait sa réponse. Voici ce qui se passe :

1. CloudFormation publie la version 2, puis demande à CodeDeploy de déplacer l'alias.
2. CodeDeploy appelle le hook (`BeforeAllowTraffic`). Au bout de 30 s, le hook répond `Failed`.
3. CodeDeploy s'arrête, puis lance un déploiement de retour en arrière. Le terminal de déploiement affiche les deux identifiants dans les événements CloudFormation (`CodeDeploy deployment started: d-...`). Ouvrez le premier dans la console CodeDeploy : il est **Failed**, sur l'événement `BeforeAllowTraffic`.
4. CloudFormation ramène la stack à la release v1 (`UPDATE_ROLLBACK_COMPLETE` dans **Events**).
5. Le script se termine par `Expected: the test hook rejected the release...`, puis `CodeDeploy says: HOOK_EXECUTION_FAILURE The deployment failed because one or more of the lifecycle event validation functions failed.`

Pour attendre moins, ajoutez `-HookDelaySeconds 10` (ou `--hook-delay 10`).

Dans le terminal d'observation, `v1 100%` du début à la fin : aucun utilisateur n'a vu la v2, pas même les 10 % du canary.

💬 *Le hook, c'est votre test automatique, lancé sur la vraie nouvelle version avant qu'elle reçoive du trafic.*

### 3. Une release progressive (12 min, surtout de l'attente)

```powershell
.\deploy.ps1 -Release v2 -Strategy Linear10PercentEvery1Minute
```

Cette fois, le hook réussit. Ensuite, pendant l'attente :

- **terminal d'observation :** la v2 gagne environ 10 % chaque minute : `v1 90% v2 10%`, puis `v1 80% v2 20%`… jusqu'à `v2 100%` ;
- **Lambda, alias `live` :** rafraîchissez. L'alias envoie une part à la version 2, par exemple 30 %, et le reste à la version 1 ;
- **CodeDeploy :** le déploiement montre le trafic qui bascule ;
- **dashboard :** une courbe par version. Les métriques arrivent avec 1 à 2 minutes de retard.

Le script rend la main quand 100 % du trafic est sur la v2 et que le hook `AfterAllowTraffic` a réussi.

💬 *Chaque palier est un point de contrôle. Si l'alarme d'erreurs se déclenche à n'importe quel moment, CodeDeploy renvoie tout seul 100 % du trafic sur la v1, sans nouveau déploiement.*

**Peu de temps :** utilisez ici `-Strategy Canary10Percent5Minutes` : 10 % pendant 5 minutes, puis 100 %. Cela prend environ 7 minutes.

**Pour refaire l'étape 3 :** prenez un nouveau nom, par exemple `-Release v4`. La release déjà en ligne ne publie pas de nouvelle version.

### 4. Une release qui déclenche l'alarme (7 min)

```powershell
.\deploy.ps1 -Release v3 -Strategy Canary10Percent5Minutes
```

Pas de `-FailHook` ici : le hook réussit, et la v3 reçoit 10 % du trafic. Au bout d'une minute environ, l'observation affiche `v2 90% v3 10%` (`v1` au lieu de `v2` si vous avez sauté l'étape 3). Ensuite, dans un troisième terminal :

```powershell
.\trigger-alarm.ps1
```

**L'effet recherché :** dans la vraie vie, l'alarme se déclenche parce que la v3 renvoie des erreurs sur ses 10 %. Ici, la v3 marche bien : on force donc l'alarme à `ALARM` avec `aws cloudwatch set-alarm-state`. C'est aussi comme ça qu'on teste un retour en arrière avant d'en avoir besoin. Le script affiche la commande, puis la répète toutes les 5 secondes. L'état forcé ne dure que jusqu'à la prochaine évaluation de l'alarme, souvent quelques secondes, et CodeDeploy ne consulte les alarmes que de temps en temps. Voici ce qui se passe :

1. `trigger-alarm` affiche `deployment: InProgress`, puis `Stopped`, avec la raison `ALARM_ACTIVE`.
2. Dans le terminal d'observation, la release précédente revient à 100 % en moins d'une minute.
3. Dans la console CodeDeploy, le déploiement est **Stopped**, et le trafic est revenu sur la version précédente.
4. CloudFormation ramène la stack en arrière. Le script de déploiement se termine par `Expected: the alarm fired...`, suivi de ce que dit CodeDeploy.
5. L'alarme revient toute seule à `OK`, puisque la fonction n'a eu aucune erreur.

💬 *Personne n'a eu à surveiller un graphique à 3 h du matin : l'alarme a décidé, et CodeDeploy a agi.*

**`-FailHook` ou l'alarme ?** Les deux restent disponibles, chacun pour son étape. Chaque déploiement règle à nouveau le hook : sans `-FailHook`, il réussit. Ne les combinez pas : un hook qui échoue arrête la release avant qu'elle reçoive du trafic, et l'alarme n'aurait alors rien à protéger.

## Messages clés

- Les utilisateurs appellent un **alias**. Une release publie une nouvelle **version**, puis déplace l'alias.
- **Tester avant le trafic** (hook), **surveiller pendant la bascule** (alarme), et **revenir en arrière automatiquement**, le tout depuis le template.
- Testez votre retour en arrière avant d'en avoir besoin : `aws cloudwatch set-alarm-state` déclenche l'alarme sans rien casser.
- La stratégie dépend du risque : `AllAtOnce` pour le dev, `Canary` ou `Linear` pour la production.
- CodeDeploy ne coûte rien de plus pour les déploiements Lambda.

## Si votre public connaît Azure

C'est comme les emplacements de déploiement (deployment slots) d'Azure App Service ou d'Azure Functions, avec un pourcentage de trafic sur le nouvel emplacement. La différence : CodeDeploy augmente lui-même le pourcentage, palier par palier, et revient tout seul en arrière si un test ou une alarme échoue.

## Dépannage

| Symptôme | Cause probable |
|---|---|
| Le déploiement se termine tout de suite et aucun trafic ne bascule | Ce nom de release est déjà en ligne. Prenez-en un nouveau (`-Release v3`) |
| Vous avez modifié `src/app.py`, redéployé, et l'API répond toujours avec l'ancien code | Même nom de release, donc pas de nouvelle version : SAM n'en publie une que pour un nouveau nom. Redéployez avec un nouveau nom (`-Release v3`) |
| `-Release` refuse `v2.1` ou `v2-beta` | Lettres et chiffres uniquement : SAM met le nom dans un identifiant logique |
| `failed to update: [FortuneFunctionAliaslive]` dans les événements des étapes 2 et 4 | Normal : c'est ainsi que CloudFormation signale une release arrêtée par CodeDeploy |
| La stack reste en `UPDATE_IN_PROGRESS`, ou un nouveau déploiement est refusé | Un déploiement CodeDeploy de l'alias est encore en cours. Attendez sa fin dans la console CodeDeploy, puis redéployez. En dernier recours : nettoyez, puis redéployez la v1 |
| L'étape 2 ou 4 ne se termine pas par `Expected: ...` | Le déploiement a échoué pour une autre raison : lisez les **Events** de la stack |
| `trigger-alarm` : `No deployment in progress` | Trop tôt ou trop tard. Lancez-le pendant que le script de déploiement attend, une fois le déploiement visible dans la console CodeDeploy |
| `trigger-alarm` se termine avec le déploiement toujours `InProgress` | CodeDeploy n'a pas réagi en 3 minutes. Vérifiez dans la console CodeDeploy que le deployment group liste bien l'alarme, puis relancez le script |
| L'observation n'affiche que `error` | L'API ne répond pas : ouvrez dans un navigateur l'URL affichée sur sa première ligne |
| Le dashboard n'affiche pas de courbe par version | Attendez 1 à 2 minutes : les métriques arrivent avec du retard |

## Coût et nettoyage

Quelques centimes pour Lambda et API Gateway. CodeDeploy ne coûte rien pour Lambda. L'alarme coûte 0,10 USD par mois. Le dashboard est gratuit dans la limite des 3 premiers dashboards du compte, puis coûte 3 USD par mois, facturés à l'heure. Nettoyez après le cours :

```powershell
.\cleanup.ps1
```

Le nettoyage supprime la stack et les logs Lambda. Il garde exprès la stack `aws-sam-cli-managed-default` : SAM y range ses fichiers, et d'autres projets peuvent s'en servir.

## Ce qui a été testé

Sur un PC, avec l'[AWS Emulator](https://docs.aws.amazon.com/emulator/) dans Docker :

- `deploy.ps1` et `deploy.sh` : la stack est créée avec la v1. Les releases v2 et v3 publient chacune une nouvelle version, et l'alias répond avec la nouvelle release. Un mauvais nom de release ou de stratégie est refusé avec un message clair ;
- le traducteur SAM : sans `AutoPublishCodeSha256`, un nouveau nom de release ne publie pas de nouvelle version ;
- le hook : il réussit, ou il échoue après le délai, avec un faux CodeDeploy. Dans l'émulateur, la fonction du hook atteint bien l'API CodeDeploy ;
- `Expected: ...` n'apparaît que si la stack a été ramenée en arrière et que CodeDeploy donne comme raison le hook (`HOOK_EXECUTION_FAILURE`) ou l'alarme (`ALARM_ACTIVE`). Tout autre échec s'affiche comme une erreur. Testé avec de fausses commandes `sam` et `aws` ; le format de date envoyé à CodeDeploy a été vérifié avec la vraie AWS CLI ;
- `trigger-alarm.ps1` et `trigger-alarm.sh`, avec un faux `aws` : ils forcent l'alarme toutes les 5 s jusqu'à l'arrêt du déploiement, et refusent de tourner s'il n'y a aucun déploiement en cours ;
- `traffic-watch.ps1` et `traffic-watch.sh`, contre une fausse API ;
- `cleanup.ps1` et `cleanup.sh` : plus aucune stack ni aucun groupe de logs.

Sur AWS (eu-central-1, 4 décembre 2026), depuis Windows PowerShell :

- `traffic-watch.ps1` sur la vraie API ;
- l'étape 2 (`-FailHook`), de la v2 vers la v3 : le hook a refusé la release, CodeDeploy a lancé un déploiement de retour en arrière, la stack a fini en `UPDATE_ROLLBACK_COMPLETE`, et le script a affiché `Expected: ...` avec la raison donnée par CodeDeploy ;
- l'étape 3 (`Linear10PercentEvery1Minute`) : le trafic a basculé palier par palier vers la nouvelle version, comme le montre `traffic-watch` ;
- l'étape 4 (`Canary10Percent5Minutes` + `trigger-alarm`) : CodeDeploy a arrêté le déploiement sur l'alarme forcée, a renvoyé le trafic vers la version précédente, et le script a affiché `Expected: the alarm fired...` ;
- le dashboard : une courbe par version.

Toutes les étapes de la démo ont tourné sur AWS. L'émulateur seul ne peut pas montrer les étapes 2 à 4 : il ne crée pas la partie CodeDeploy de SAM.

## Pour aller plus loin

- [Déployer progressivement des applications serverless avec AWS SAM](https://docs.aws.amazon.com/serverless-application-model/latest/developerguide/automating-updates-to-serverless-apps.html)
- [AWS::Serverless::Function, AutoPublishAlias et AutoPublishCodeSha256](https://docs.aws.amazon.com/serverless-application-model/latest/developerguide/sam-resource-function.html)
- [Applications CodeDeploy pour AWS Lambda](https://docs.aws.amazon.com/codedeploy/latest/userguide/applications-create-lambda.html)
