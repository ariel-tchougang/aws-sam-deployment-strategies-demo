# 🧭 Demo Scenario (5–8 min)

## Prerequisites
Ensure you have AWS CLI configured with appropriate credentials and region.

## 1. Initial Deployment v1
Deploy the first version using AllAtOnce strategy:

**Bash:**
```bash
./scripts/deploy.sh --release v1 --strategy AllAtOnce
```

**PowerShell:**
```powershell
.\scripts\deploy.ps1 -ReleaseName v1 -DeploymentStrategy AllAtOnce
```

Retrieve the API endpoint from the CloudFormation outputs, then monitor traffic:

**Bash:**
```bash
./scripts/traffic-watch.sh https://<api-id>.execute-api.<region>.amazonaws.com/fortune
```

**PowerShell:**
```powershell
.\scripts\traffic-watch.ps1 https://<api-id>.execute-api.<region>.amazonaws.com/fortune
```
**Expected**: All requests return v1 responses.

---

## 2. Deployment v2 with Canary + Hook Failure (auto rollback)
**Important**: Before deploying v2, you need to make a code change to trigger CodeDeploy. 

Edit `src/app.py` and change line 5 to add different messages:
```python
RESPONSES = ["Hello world from {version}", "{version} says hi", "{version} online ✅", "Brand new release {version} 🚀"]
```

Then deploy v2 with intentional hook failure to demonstrate rollback:

**Bash:**
```bash
./scripts/deploy.sh --release v2 --strategy Canary10Percent5Minutes --fail-hook true
```

**PowerShell:**
```powershell
.\scripts\deploy.ps1 -ReleaseName v2 -DeploymentStrategy Canary10Percent5Minutes -FailHook true
```

**What to observe:**
- **CodeDeploy Console**: Navigate to Applications → find auto-created application → view deployment failure
- **CloudWatch Dashboard**: Shows error metrics and alarm triggers
- **Traffic**: Remains on v1 due to automatic rollback
- **Hook failure**: PreTraffic hook intentionally fails, preventing traffic shift

---

## 3. Deployment v2 with Linear (success)
**Note**: If you ran step 2, the code change is already made. If not, make the same code change as in step 2.

Deploy v2 successfully with gradual traffic shifting:

**Bash:**
```bash
./scripts/deploy.sh --release v2 --strategy Linear10PercentEvery1Minute --fail-hook false
```

**PowerShell:**
```powershell
.\scripts\deploy.ps1 -ReleaseName v2 -DeploymentStrategy Linear10PercentEvery1Minute -FailHook false
```

Monitor the gradual rollout:

**Bash:**
```bash
./scripts/traffic-watch.sh https://<api-id>.execute-api.<region>.amazonaws.com/fortune
```

**PowerShell:**
```powershell
.\scripts\traffic-watch.ps1 https://<api-id>.execute-api.<region>.amazonaws.com/fortune
```

**What to observe:**
- **CodeDeploy Console**: Traffic shifts incrementally (10% → 20% → 30% → ... → 100%)
- **Lambda Console**: Go to Functions → FortuneFunction → Aliases → live to see traffic weighting
- **Traffic Monitor**: Shows evolving v1/v2 distribution in real-time
- **Duration**: Complete rollout takes ~10 minutes

---

## 🧹 Cleanup
Delete the CloudFormation stack:
```bash
aws cloudformation delete-stack --stack-name sam-deploy-strategies-demo
```

## 🔧 Troubleshooting

### "FortuneFunctionAliaslive failed to update" Error
If you encounter this error, it means the Lambda alias is locked by an ongoing deployment. To resolve:

1. **Delete the stack completely:**
   ```bash
   aws cloudformation delete-stack --stack-name sam-deploy-strategies-demo
   ```

2. **Wait for deletion to complete:**
   ```bash
   aws cloudformation wait stack-delete-complete --stack-name sam-deploy-strategies-demo
   ```

3. **Redeploy from scratch:**
   ```bash
   ./scripts/deploy.sh --release v1 --strategy AllAtOnce
   ```

### CodeDeploy Application Cleanup
If the stack deletion fails, manually delete the CodeDeploy application:
```bash
aws deploy delete-application --application-name sam-deploy-strategies-demo-ServerlessDeploymentApplication
```

## 💡 Tips
**Bash custom parameters:**
```bash
./scripts/deploy.sh --region us-west-2 --profile myprofile --stack-name my-demo --release beta
```

**PowerShell custom parameters:**
```powershell
.\scripts\deploy.ps1 -Region us-west-2 -Profile myprofile -StackName my-demo -ReleaseName beta
```

- Try different strategies: `AllAtOnce`, `Canary10Percent5Minutes`, `Linear10PercentEvery1Minute`
- Test with any release name: `beta`, `v3`, `staging`, etc.