<#
Deletes the demo: the stack (API, functions, CodeDeploy application, alarm, dashboard),
then the Lambda logs, which Lambda creates itself so the stack doesn't delete them.

  .\cleanup.ps1
  Other options: -StackName, -Region (default eu-central-1), -AwsProfile
#>
param(
    [string]$StackName = 'sam-deploy-strategies-demo',
    [string]$Region = 'eu-central-1',
    [string]$AwsProfile = ''
)
. (Join-Path $PSScriptRoot 'common.ps1')

Write-Host "== Deleting $StackName in $Region" -ForegroundColor Cyan
sam delete --stack-name $StackName --no-prompts @(Get-AwsArgs)
if ($LASTEXITCODE -ne 0) {
    throw "Deleting $StackName failed. A deployment in progress? Wait for its end, then try again."
}

foreach ($prefix in @("/aws/lambda/$StackName-", "/aws/lambda/CodeDeployHook_$StackName")) {
    $groups = aws logs describe-log-groups --log-group-name-prefix $prefix `
        --query 'logGroups[].logGroupName' --output text @(Get-AwsArgs)
    Assert-Ok 'Listing the log groups'
    foreach ($group in ("$groups" -split '\s+' | Where-Object { $_ -and $_ -ne 'None' })) {
        aws logs delete-log-group --log-group-name $group @(Get-AwsArgs)
        Assert-Ok "Deleting the log group $group"
        Write-Host "Deleted the log group $group"
    }
}
Write-Host "`nDone." -ForegroundColor Green
