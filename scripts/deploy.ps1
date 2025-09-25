param(
    [string]$Region,
    [string]$Profile,
    [string]$ReleaseName,
    [string]$FailHook,
    [string]$DeploymentStrategy,
    [string]$StackName
)

$STACK_NAME = if ($StackName) { $StackName } elseif ($env:STACK_NAME) { $env:STACK_NAME } else { "sam-deploy-strategies-demo" }
$STRATEGY = if ($DeploymentStrategy) { $DeploymentStrategy } elseif ($env:STRATEGY) { $env:STRATEGY } else { "Canary10Percent5Minutes" }
$RELEASE = if ($ReleaseName) { $ReleaseName } elseif ($env:RELEASE) { $env:RELEASE } else { "v1" }
$FAIL_HOOK = if ($FailHook) { $FailHook } elseif ($env:FAIL_HOOK) { $env:FAIL_HOOK } else { "false" }

$awsArgs = @()
if ($Region) { $awsArgs += "--region", $Region }
if ($Profile) { $awsArgs += "--profile", $Profile }

sam build

sam deploy --stack-name $STACK_NAME --capabilities CAPABILITY_IAM --resolve-s3 --parameter-overrides "DeployStrategy=$STRATEGY" "ReleaseName=$RELEASE" "FailHook=$FAIL_HOOK" --no-fail-on-empty-changeset @awsArgs

Write-Host ""
Write-Host "➡️  CloudFormation Outputs:"
aws cloudformation describe-stacks --stack-name $STACK_NAME --query "Stacks[0].Outputs" --output table @awsArgs