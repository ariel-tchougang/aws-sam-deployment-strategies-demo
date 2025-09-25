# 🧭 Scénario de démo (5–8 min)

## Prérequis
Assurez-vous d'avoir AWS CLI configuré avec les bonnes credentials et région.

## 1. Déploiement initial v1
Déployer la première version avec la stratégie AllAtOnce :

**Bash :**
```bash
./scripts/deploy.sh --release v1 --strategy AllAtOnce
```

**PowerShell :**
```powershell
.\scripts\deploy.ps1 -ReleaseName v1 -DeploymentStrategy AllAtOnce
```

Récupérer l'endpoint API depuis les sorties CloudFormation, puis surveiller le trafic :

**Bash :**
```bash
./scripts/traffic-watch.sh https://<api-id>.execute-api.<region>.amazonaws.com/fortune
```

**PowerShell :**
```powershell
.\scripts\traffic-watch.ps1 https://<api-id>.execute-api.<region>.amazonaws.com/fortune
```
**Attendu** : Toutes les requêtes retournent des réponses v1.

---

## 2. Déploiement v2 en Canary + échec hook (rollback auto)
**Important** : Avant de déployer v2, vous devez faire un changement de code pour déclencher CodeDeploy.

Éditer `src/app.py` et changer la ligne 5 pour ajouter des messages différents :
```python
RESPONSES = ["Hello world from {version}", "{version} says hi", "{version} online ✅", "Brand new release {version} 🚀"]
```

Puis déployer v2 avec échec intentionnel du hook pour démontrer le rollback :

**Bash :**
```bash
./scripts/deploy.sh --release v2 --strategy Canary10Percent5Minutes --fail-hook true
```

**PowerShell :**
```powershell
.\scripts\deploy.ps1 -ReleaseName v2 -DeploymentStrategy Canary10Percent5Minutes -FailHook true
```

**À observer :**
- **Console CodeDeploy** : Naviguer vers Applications → trouver l'application auto-créée → voir l'échec du déploiement
- **Dashboard CloudWatch** : Affiche les métriques d'erreur et déclenchement d'alarmes
- **Trafic** : Reste sur v1 grâce au rollback automatique
- **Échec du hook** : Le hook PreTraffic échoue intentionnellement, empêchant le basculement

---

## 3. Déploiement v2 en Linear (succès)
**Note** : Si vous avez exécuté l'étape 2, le changement de code est déjà fait. Sinon, faire le même changement de code que dans l'étape 2.

Déployer v2 avec succès et basculement graduel du trafic :

**Bash :**
```bash
./scripts/deploy.sh --release v2 --strategy Linear10PercentEvery1Minute --fail-hook false
```

**PowerShell :**
```powershell
.\scripts\deploy.ps1 -ReleaseName v2 -DeploymentStrategy Linear10PercentEvery1Minute -FailHook false
```

Surveiller le déploiement graduel :

**Bash :**
```bash
./scripts/traffic-watch.sh https://<api-id>.execute-api.<region>.amazonaws.com/fortune
```

**PowerShell :**
```powershell
.\scripts\traffic-watch.ps1 https://<api-id>.execute-api.<region>.amazonaws.com/fortune
```

**À observer :**
- **Console CodeDeploy** : Le trafic bascule par paliers (10% → 20% → 30% → ... → 100%)
- **Console Lambda** : Aller dans Functions → FortuneFunction → Aliases → live pour voir la pondération
- **Moniteur de trafic** : Affiche l'évolution de la distribution v1/v2 en temps réel
- **Durée** : Le déploiement complet prend ~10 minutes

---

## 🧹 Nettoyage
Supprimer la stack CloudFormation :
```bash
aws cloudformation delete-stack --stack-name sam-deploy-strategies-demo
```

## 🔧 Dépannage

### Erreur "FortuneFunctionAliaslive failed to update"
Si vous rencontrez cette erreur, cela signifie que l'alias Lambda est verrouillé par un déploiement en cours. Pour résoudre :

1. **Supprimer complètement la stack :**
   ```bash
   aws cloudformation delete-stack --stack-name sam-deploy-strategies-demo
   ```

2. **Attendre la fin de la suppression :**
   ```bash
   aws cloudformation wait stack-delete-complete --stack-name sam-deploy-strategies-demo
   ```

3. **Redéployer depuis zéro :**
   ```bash
   ./scripts/deploy.sh --release v1 --strategy AllAtOnce
   ```

### Nettoyage de l'application CodeDeploy
Si la suppression de la stack échoue, supprimer manuellement l'application CodeDeploy :
```bash
aws deploy delete-application --application-name sam-deploy-strategies-demo-ServerlessDeploymentApplication
```

## 💡 Conseils
**Paramètres personnalisés Bash :**
```bash
./scripts/deploy.sh --region us-west-2 --profile monprofil --stack-name ma-demo --release beta
```

**Paramètres personnalisés PowerShell :**
```powershell
.\scripts\deploy.ps1 -Region us-west-2 -Profile monprofil -StackName ma-demo -ReleaseName beta
```

- Tester différentes stratégies : `AllAtOnce`, `Canary10Percent5Minutes`, `Linear10PercentEvery1Minute`
- Tester avec n'importe quel nom de release : `beta`, `v3`, `staging`, etc.