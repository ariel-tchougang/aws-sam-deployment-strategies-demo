# 🚀 AWS SAM Deployment Strategies Demo

> **Master the art of safe serverless deployments with AWS Lambda, CodeDeploy, and SAM!**

Welcome to the ultimate playground for learning AWS serverless deployment strategies. This demo showcases how to deploy Lambda functions safely using different traffic-shifting patterns, complete with automatic rollbacks, monitoring, and real-world failure scenarios.

![SAM Deployment Strategies Demo](images/sam-deployment-strategies.png)

## 🎯 What You'll Learn

- **Deployment Strategies**: Experience AllAtOnce, Canary, and Linear deployment patterns
- **Automatic Rollbacks**: Watch CodeDeploy automatically revert failed deployments
- **Traffic Shifting**: See gradual traffic migration between Lambda versions in action
- **Monitoring & Alarms**: Observe CloudWatch dashboards and alarms during deployments
- **Hook Validation**: Learn how pre/post-traffic hooks can prevent bad deployments

## 🏗️ Architecture

This demo creates a simple "Fortune Cookie" API that returns different messages based on the deployed version. The infrastructure includes:

- **AWS Lambda Function** with versioning and aliases
- **API Gateway** for HTTP endpoints
- **CodeDeploy Application** for deployment orchestration
- **CloudWatch Alarms** for automatic rollback triggers
- **CloudWatch Dashboard** for real-time monitoring
- **Pre/Post Traffic Hooks** for deployment validation

## 🎮 Quick Start

### Prerequisites
- AWS CLI configured with appropriate credentials
- AWS SAM CLI installed
- Bash or PowerShell environment

### 🚀 Launch the Demo

Choose your preferred environment:

**📋 [English Demo Scenario](demo_scenario_en.md)** - Step-by-step guide in English

**📋 [Scénario de Démo Français](demo_scenario_fr.md)** - Guide détaillé en français

Both guides include commands for **Bash** and **PowerShell** environments!

## 🛠️ Available Deployment Strategies

| Strategy | Description | Use Case |
|----------|-------------|----------|
| `AllAtOnce` | Immediate full deployment | Development/testing environments |
| `Canary10Percent5Minutes` | 10% traffic for 5 minutes, then 100% | Production with quick validation |
| `Linear10PercentEvery1Minute` | Gradual 10% increments every minute | Production with extended monitoring |

## 🎛️ Customization Options

Both deployment scripts support flexible parameters:

### Bash
```bash
./scripts/deploy.sh --region us-west-2 --profile myprofile --release v3 --strategy Canary10Percent5Minutes --fail-hook false --stack-name my-demo
```

### PowerShell
```powershell
.\scripts\deploy.ps1 -Region us-west-2 -Profile myprofile -ReleaseName v3 -DeploymentStrategy Canary10Percent5Minutes -FailHook false -StackName my-demo
```

## 🔍 What Makes This Demo Special

- **Real-world scenarios**: Simulates actual production deployment challenges
- **Cross-platform**: Works on Windows, macOS, and Linux
- **Educational**: Perfect for learning AWS deployment best practices
- **Interactive**: Watch deployments happen in real-time through AWS Console
- **Safe**: Demonstrates rollback mechanisms that protect production systems

## 🎭 Demo Scenarios

1. **🟢 Successful Deployment**: Watch a smooth v1 → v2 transition
2. **🔴 Failed Deployment**: See automatic rollback when hooks fail
3. **📊 Gradual Rollout**: Observe incremental traffic shifting with monitoring

## 🧹 Cleanup

Don't forget to clean up resources after the demo:
```bash
aws cloudformation delete-stack --stack-name sam-deploy-strategies-demo
```

## 🤝 Contributing

Found an issue or have an improvement? Feel free to contribute! This demo is designed to be educational and continuously improved.

## 📚 Learn More

- [AWS SAM Documentation](https://docs.aws.amazon.com/serverless-application-model/)
- [AWS CodeDeploy for Lambda](https://docs.aws.amazon.com/codedeploy/latest/userguide/applications-create-lambda.html)
- [Lambda Deployment Preferences](https://docs.aws.amazon.com/serverless-application-model/latest/developerguide/automating-updates-to-serverless-apps.html)

---

**Ready to deploy like a pro?** 🚀 Start with the [Demo Scenario Guide](demo_scenario_en.md) and experience the power of safe serverless deployments!