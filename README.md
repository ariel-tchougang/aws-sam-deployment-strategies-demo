# Quick Demo: Safe Lambda Releases with SAM and CodeDeploy (15 to 25 min)

*Version française : [README.fr.md](README.fr.md)*

![SAM Deployment Strategies Demo](images/sam-deployment-strategies.png)

**The story:** your team runs an API in production, and a new release is ready. If you send it to all users at once and it is broken, everyone sees the problem at the same time. Then you need another deployment to fix it. With SAM and CodeDeploy, a few lines in the template change that:

- a test checks the new release before it gets any traffic;
- the release then gets a growing share of the traffic;
- if anything goes wrong, CodeDeploy goes back to the previous release by itself.

The API is a small "fortune" service. `GET /fortune` answers with a message and the release that answered:

```json
{"version": "v1", "msg": "v1 online", "executedVersion": "1", "deployment_strategy": "AllAtOnce"}
```

## How It Works

| Piece in [template.yaml](template.yaml) | What it does |
|---|---|
| `AutoPublishAlias: live` | Each release publishes a new Lambda version. The API always calls the alias `live`, never a version |
| `AutoPublishCodeSha256: !Ref ReleaseName` | A new release name is enough to publish a new version: no need to edit the code |
| `DeploymentPreference` | CodeDeploy moves the alias from the old version to the new one, following the chosen strategy |
| `Hooks` (PreTraffic, PostTraffic) | A function that tests the release before and after the move. If it says no, CodeDeploy rolls back |
| `Alarms` | If the alias reports an error during the move, CodeDeploy rolls back |

| Strategy | What it does | Time |
|---|---|---|
| `AllAtOnce` | 100% of the traffic moves at once | About 1 min |
| `Canary10Percent5Minutes` | 10% for 5 minutes, then 100% | About 7 min |
| `Linear10PercentEvery1Minute` | 10% more every minute | About 12 min |

## Files

| File | Role |
|---|---|
| [template.yaml](template.yaml) | The API, the function and its alias, the release policy, the test hook, the alarm and a dashboard |
| [src/app.py](src/app.py) | The API: answers with its release name |
| [src/hook.py](src/hook.py) | The test hook. It passes, or it fails on purpose when `FailHook` is `true` |
| `scripts/deploy.*` | Deploys a release, with a strategy |
| `scripts/traffic-watch.*` | Calls the API without stopping and shows which release answered |
| `scripts/trigger-alarm.*` | Forces the error alarm to `ALARM` during a deployment (step 4) |
| `scripts/cleanup.*` | Deletes everything |

## Before Class

You need the **AWS CLI** and the **SAM CLI**. No Python is needed on your PC: the functions use only the AWS SDK, which Lambda already has.

In PowerShell:

```powershell
cd C:\temp\aws-demos\aws-sam-deployment-strategies-demo\scripts
aws sts get-caller-identity                         # the right account?
.\deploy.ps1 -Release v1 -Strategy AllAtOnce        # about 3 minutes
```

The first deployment creates the stack and the alias points straight to version 1: there is no older version to move traffic from.

**Git Bash, Linux or CloudShell:** in the same folder, use `bash deploy.sh --release v1 --strategy AllAtOnce`. Every script has the same options in bash, written `--release`, `--strategy`, `--fail-hook`, and so on.

- **Another Region:** add `-Region eu-west-3` (or `--region eu-west-3`) to **every** script. Default: eu-central-1.
- **An AWS profile:** add `-AwsProfile my-profile` (or `--profile my-profile`).
- **PowerShell refuses the scripts:** run `Set-ExecutionPolicy -Scope Process Bypass` first.
- **You already gave this demo:** the stack is probably on v2. Put v1 back: `.\deploy.ps1 -Release v1 -Strategy AllAtOnce` (about 2 minutes).

Open these tabs:

- Lambda > the function `sam-deploy-strategies-demo-FortuneFunction-...` > **Aliases** > `live`;
- CodeDeploy > **Deployments**;
- CloudWatch > the dashboard (link in the `DashboardUrl` output);
- CloudFormation > the stack `sam-deploy-strategies-demo` > **Events**.

Keep two terminals open in the `scripts` folder: one to deploy, one to watch the traffic. Step 4 needs a third one, because the deploy terminal waits for the end of the deployment.

## Steps

Choose your path:

| Path | Steps | Time |
|---|---|---|
| Test, then gradual release | 1, 2, 3 | 20 min |
| Test, then alarm | 1, 2, 4 | 15 min |
| Everything | 1, 2, 3 (with Canary), 4 | 25 min |

### 1. The setup (3 min)

1. Show [template.yaml](template.yaml): `AutoPublishAlias`, then `DeploymentPreference`.
   💬 *The whole release policy fits in a few lines: how to move the traffic, what to test, what to watch.*
2. Lambda console, alias `live`: it points to version 1, with 100% of the traffic.
3. In the second terminal:
   ```powershell
   .\traffic-watch.ps1
   ```
   A line every few seconds: `v1 100%`. Leave it running until the end.

💬 *Users call the alias, never a version. Releasing means moving the alias.*

### 2. A release that fails its test (4 min)

**No need to edit `src/app.py` first** (the old scenario asked for it). The new release name is what makes SAM publish a new Lambda version (`AutoPublishCodeSha256: !Ref ReleaseName`). Release v2 answers `"version": "v2"`, and its message names v2.

```powershell
.\deploy.ps1 -Release v2 -Strategy Canary10Percent5Minutes -FailHook
```

**The effect we're after:** with `-FailHook`, the test hook "tests" release v2 for 30 seconds, then rejects it. This happens on purpose: a real hook would call the new version and check its answer. Here is what happens:

1. CloudFormation publishes version 2, then asks CodeDeploy to move the alias.
2. CodeDeploy calls the hook (`BeforeAllowTraffic`). After 30 s, the hook answers `Failed`.
3. CodeDeploy stops, then starts a rollback deployment. The deploy terminal shows both IDs in the CloudFormation events (`CodeDeploy deployment started: d-...`). Open the first one in the CodeDeploy console: it is **Failed**, on the `BeforeAllowTraffic` event.
4. CloudFormation rolls the stack back to release v1 (`UPDATE_ROLLBACK_COMPLETE` in **Events**).
5. The script ends with `Expected: the test hook rejected the release...`, then `CodeDeploy says: HOOK_EXECUTION_FAILURE The deployment failed because one or more of the lifecycle event validation functions failed.`

To shorten the wait, add `-HookDelaySeconds 10` (or `--hook-delay 10`).

In the watch terminal, `v1 100%` all along: not a single user saw v2, not even the 10% of the canary.

💬 *The hook is your automated test, run against the real new version before it gets any traffic.*

### 3. A gradual release (12 min, mostly waiting)

```powershell
.\deploy.ps1 -Release v2 -Strategy Linear10PercentEvery1Minute
```

This time the hook passes. Then, while you wait:

- **watch terminal:** v2 gets about 10% more every minute: `v1 90% v2 10%`, then `v1 80% v2 20%`... until `v2 100%`;
- **Lambda, alias `live`:** refresh it. The alias sends a weight to version 2, for example 30%, and the rest to version 1;
- **CodeDeploy:** the deployment shows the traffic moving;
- **dashboard:** one curve per version. The metrics arrive with a delay of 1 to 2 minutes.

The script returns when 100% of the traffic is on v2 and the `AfterAllowTraffic` hook has passed.

💬 *Each step is a checkpoint. If the error alarm fires at any time, CodeDeploy sends 100% of the traffic back to v1 by itself, without a new deployment.*

**Short on time:** use `-Strategy Canary10Percent5Minutes` here: 10% for 5 minutes, then 100%. That takes about 7 minutes.

**To run step 3 again:** use a new name, for example `-Release v4`. The release that is already live doesn't publish a new version.

### 4. A release that triggers the alarm (7 min)

```powershell
.\deploy.ps1 -Release v3 -Strategy Canary10Percent5Minutes
```

No `-FailHook` here: the hook passes, and v3 gets 10% of the traffic. After about a minute, the watch shows `v2 90% v3 10%` (`v1` instead of `v2` if you skipped step 3). Then, in a third terminal:

```powershell
.\trigger-alarm.ps1
```

**The effect we're after:** in real life, the alarm fires because v3 returns errors on its 10%. Here v3 works fine, so we force the alarm to `ALARM` with `aws cloudwatch set-alarm-state`. This is also how you test a rollback before you need it. The script shows the command, then repeats it every 5 seconds. The forced state lasts only until the alarm's next evaluation, often a few seconds, and CodeDeploy checks the alarms from time to time. Here is what happens:

1. `trigger-alarm` shows `deployment: InProgress`, then `Stopped`, with the reason `ALARM_ACTIVE`.
2. In the watch terminal, the previous release is back to 100% within a minute.
3. In the CodeDeploy console, the deployment is **Stopped**, and the traffic went back to the previous version.
4. CloudFormation rolls the stack back. The deploy script ends with `Expected: the alarm fired...`, followed by what CodeDeploy says.
5. The alarm goes back to `OK` by itself, because the function had no errors.

💬 *Nobody had to watch a graph at 3 a.m.: the alarm decided, and CodeDeploy acted.*

**`-FailHook` or the alarm?** Both stay available, one per step. Each deployment sets the hook again: without `-FailHook`, it passes. Don't combine them: a hook that fails stops the release before it gets any traffic, so the alarm would have nothing to protect.

## Key Messages

- Users call an **alias**. A release publishes a new **version**, then moves the alias.
- **Test before traffic** (hook), **watch during the move** (alarm), and **roll back automatically**, all from the template.
- Test your rollback before you need it: `aws cloudwatch set-alarm-state` fires the alarm without breaking anything.
- The strategy depends on the risk: `AllAtOnce` for dev, `Canary` or `Linear` for production.
- CodeDeploy costs nothing extra for Lambda deployments.

## If Your Audience Knows Azure

It's like the deployment slots of Azure App Service or Azure Functions, with a traffic percentage on the new slot. The difference: CodeDeploy raises the percentage by itself, step by step, and goes back by itself if a test or an alarm fails.

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| The deployment ends at once and no traffic moves | That release name is already live. Use a new one (`-Release v3`) |
| You edited `src/app.py`, deployed, and the API still answers with the old code | Same release name, so no new version: SAM publishes one only for a new name. Deploy with a new name (`-Release v3`) |
| `-Release` rejects `v2.1` or `v2-beta` | Letters and digits only: SAM puts the name in a logical ID |
| `failed to update: [FortuneFunctionAliaslive]` in the events of steps 2 and 4 | Normal: this is how CloudFormation reports a release that CodeDeploy stopped |
| The stack is stuck in `UPDATE_IN_PROGRESS`, or a new deployment is refused | A CodeDeploy deployment of the alias is still running. Wait for its end in the CodeDeploy console, then deploy again. Last resort: clean up, then deploy v1 again |
| Step 2 or 4 doesn't end with `Expected: ...` | The deployment failed for another reason: read the stack's **Events** |
| `trigger-alarm`: `No deployment in progress` | Too early or too late. Run it while the deploy script is waiting, once the deployment shows in the CodeDeploy console |
| `trigger-alarm` ends with the deployment still `InProgress` | CodeDeploy didn't react within 3 minutes. Check in the CodeDeploy console that the deployment group lists the alarm, then run the script again |
| The watch prints only `error` | The API does not answer: open the URL shown on its first line in a browser |
| The dashboard shows no curve per version | Wait 1 to 2 minutes: the metrics arrive with a delay |

## Cost and Cleanup

A few cents for Lambda and API Gateway. CodeDeploy costs nothing for Lambda. The alarm costs USD 0.10 a month. The dashboard is free within the first 3 dashboards of the account, and USD 3 a month after that, charged by the hour. Clean up after class:

```powershell
.\cleanup.ps1
```

The cleanup deletes the stack and the Lambda logs. It leaves the `aws-sam-cli-managed-default` stack on purpose: SAM keeps its files there, and other projects may use it.

## What Was Tested

On a PC, with the [AWS Emulator](https://docs.aws.amazon.com/emulator/) in Docker:

- `deploy.ps1` and `deploy.sh`: the stack is created with v1. Releases v2 and v3 each publish a new version, and the alias answers with the new release. A wrong release name or strategy is refused with a clear message;
- the SAM translator: without `AutoPublishCodeSha256`, a new release name doesn't publish a new version;
- the hook: it passes, or it fails after the delay, with a fake CodeDeploy. In the emulator, the hook function reaches the CodeDeploy API;
- `Expected: ...` appears only when the stack was rolled back and CodeDeploy gives the hook (`HOOK_EXECUTION_FAILURE`) or the alarm (`ALARM_ACTIVE`) as the reason. Any other failure is shown as an error. Tested with fake `sam` and `aws` commands; the time format given to CodeDeploy was checked with the real AWS CLI;
- `trigger-alarm.ps1` and `trigger-alarm.sh`, with a fake `aws`: they set the alarm every 5 s until the deployment stops, and refuse to run when no deployment is in progress;
- `traffic-watch.ps1` and `traffic-watch.sh`, against a fake API;
- `cleanup.ps1` and `cleanup.sh`: no stack and no log group left.

On AWS (eu-central-1, December 4, 2026), from Windows PowerShell:

- `traffic-watch.ps1` on the real API;
- step 2 (`-FailHook`), from v2 to v3: the hook rejected the release, CodeDeploy started a rollback deployment, the stack ended in `UPDATE_ROLLBACK_COMPLETE`, and the script printed `Expected: ...` with the reason from CodeDeploy;
- step 3 (`Linear10PercentEvery1Minute`): the traffic moved step by step to the new version, as seen in `traffic-watch`;
- step 4 (`Canary10Percent5Minutes` + `trigger-alarm`): CodeDeploy stopped the deployment on the forced alarm, sent the traffic back to the previous version, and the script printed `Expected: the alarm fired...`;
- the dashboard: one curve per version.

All the steps of the demo ran on AWS. The emulator alone can't show steps 2 to 4: it doesn't create the CodeDeploy part of SAM.

## Learn More

- [Deploying serverless applications gradually with AWS SAM](https://docs.aws.amazon.com/serverless-application-model/latest/developerguide/automating-updates-to-serverless-apps.html)
- [AWS::Serverless::Function, AutoPublishAlias and AutoPublishCodeSha256](https://docs.aws.amazon.com/serverless-application-model/latest/developerguide/sam-resource-function.html)
- [CodeDeploy applications for AWS Lambda](https://docs.aws.amazon.com/codedeploy/latest/userguide/applications-create-lambda.html)
