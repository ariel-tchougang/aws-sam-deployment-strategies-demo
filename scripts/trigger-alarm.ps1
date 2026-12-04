<#
Forces the error alarm to ALARM during a deployment, as if the new release returned errors.
CodeDeploy then stops the deployment and sends all the traffic back to the previous version.
Run it while a deployment is in progress, for example during the 10% of a canary:

  .\deploy.ps1 -Release v3 -Strategy Canary10Percent5Minutes      # first terminal
  .\trigger-alarm.ps1                                              # another terminal
  Other options: -StackName, -Region (default eu-central-1), -AwsProfile

"set-alarm-state" lasts only until the alarm's next evaluation, often a few seconds, and
CodeDeploy checks the alarms from time to time. So the script sets the alarm again every
5 seconds, until CodeDeploy reacts (3 minutes at most).
#>
param(
    [string]$StackName = 'sam-deploy-strategies-demo',
    [string]$Region = 'eu-central-1',
    [string]$AwsProfile = ''
)
. (Join-Path $PSScriptRoot 'common.ps1')

$alarm = Get-StackResource 'LambdaErrorAlarm'
$deployment = @(Get-Deployments @('--include-only-statuses', 'InProgress')) | Select-Object -First 1
if (-not $deployment) {
    throw ("No deployment in progress. Start one first, for example:`n" +
        "  .\deploy.ps1 -Release v3 -Strategy Canary10Percent5Minutes`n" +
        'then run this script while the new release has 10% of the traffic.')
}

Write-Host "Deployment $deployment in progress. Every 5 s until CodeDeploy reacts:"
Write-Host "  aws cloudwatch set-alarm-state --alarm-name $alarm --state-value ALARM --state-reason `"...`""
foreach ($i in 1..36) {
    aws cloudwatch set-alarm-state --alarm-name $alarm --state-value ALARM `
        --state-reason 'Demo: set by hand with trigger-alarm' @(Get-AwsArgs)
    Assert-Ok 'Setting the alarm'
    $status = "$(aws deploy get-deployment --deployment-id $deployment --query 'deploymentInfo.status' --output text @(Get-AwsArgs))".Trim()
    Assert-Ok 'Reading the deployment'
    Write-Host "$((Get-Date).ToString('HH:mm:ss'))  alarm: ALARM   deployment: $status"
    if ($status -notin @('InProgress', 'Created', 'Queued', 'Ready')) { break }
    Start-Sleep -Seconds 5
}

Write-Host ''
aws deploy get-deployment --deployment-id $deployment @(Get-AwsArgs) --output text `
    --query 'deploymentInfo.[status, errorInformation.code, errorInformation.message]'
Write-Host 'The alarm goes back to OK by itself at its next evaluation: the function had no errors.'
