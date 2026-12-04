<#
Deploys a release of the API. The first run creates the stack. The next ones change the
release: CodeDeploy then moves the traffic with the chosen strategy, and the script waits
until the end (about 10 minutes with Linear10PercentEvery1Minute).

  .\deploy.ps1 -Release v1 -Strategy AllAtOnce
  .\deploy.ps1 -Release v2 -Strategy Canary10Percent5Minutes -FailHook
  .\deploy.ps1 -Release v2 -Strategy Linear10PercentEvery1Minute
  .\deploy.ps1 -Release v3 -Strategy Canary10Percent5Minutes     # then .\trigger-alarm.ps1
  Other options: -HookDelaySeconds 30, -StackName, -Region (default eu-central-1), -AwsProfile
#>
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9]+$')]
    [string]$Release,
    [Parameter(Mandatory)]
    [ValidateSet('AllAtOnce', 'Canary10Percent5Minutes', 'Linear10PercentEvery1Minute')]
    [string]$Strategy,
    [switch]$FailHook,
    [ValidateRange(0, 300)]
    [int]$HookDelaySeconds = 30,
    [string]$StackName = 'sam-deploy-strategies-demo',
    [string]$Region = 'eu-central-1',
    [string]$AwsProfile = ''
)
. (Join-Path $PSScriptRoot 'common.ps1')

# Deployments created after this time belong to this run
$started = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
$fail = if ($FailHook) { 'true' } else { 'false' }
Write-Host "== Deploying release $Release ($Strategy, test hook fails: $fail) in $Region" -ForegroundColor Cyan
# No "sam build" needed: the functions use only the AWS SDK, which Lambda provides.
# --template-file: never pick up an old .aws-sam\build folder.
sam deploy --template-file (Join-Path $Root 'template.yaml') --stack-name $StackName `
    --capabilities CAPABILITY_IAM --resolve-s3 --no-confirm-changeset --no-fail-on-empty-changeset `
    --parameter-overrides "DeployStrategy=$Strategy" "ReleaseName=$Release" "FailHook=$fail" "HookDelaySeconds=$HookDelaySeconds" `
    @(Get-AwsArgs)
if ($LASTEXITCODE -ne 0) {
    # A release stopped by CodeDeploy (test hook or alarm) ends with the stack rolled back.
    # Any other failure is a real one.
    $status = try {
        "$(aws cloudformation describe-stacks --stack-name $StackName @(Get-AwsArgs) `
            --query 'Stacks[0].StackStatus' --output text 2>$null)".Trim()
    } catch { '' }
    $reason = if ($status -eq 'UPDATE_ROLLBACK_COMPLETE') { Get-StopReason $started } else { '' }
    Write-Host ''
    if ($reason -like 'HOOK_EXECUTION_FAILURE*') {
        Write-Host 'Expected: the test hook rejected the release. CodeDeploy stopped before the new' -ForegroundColor Yellow
        Write-Host 'version got any traffic, and CloudFormation rolled the stack back.' -ForegroundColor Yellow
    } elseif ($reason -like 'ALARM_ACTIVE*') {
        Write-Host 'Expected: the alarm fired. CodeDeploy sent all the traffic back to the previous' -ForegroundColor Yellow
        Write-Host 'version, and CloudFormation rolled the stack back.' -ForegroundColor Yellow
    } else {
        throw "The deployment failed. See the CloudFormation events of $StackName."
    }
    Write-Host "CodeDeploy says: $($reason -replace '\t', ' ')"
    exit 0
}

Write-Host "`nOutputs:"
aws cloudformation describe-stacks --stack-name $StackName @(Get-AwsArgs) `
    --query 'Stacks[0].Outputs[].[OutputKey, OutputValue]' --output table
