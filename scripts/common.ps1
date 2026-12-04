# Shared by the other scripts. Reads nothing and changes nothing by itself.
# The scripts that load it define $Region, $AwsProfile and $StackName.
$ErrorActionPreference = 'Stop'
$Root = Split-Path $PSScriptRoot -Parent

function Get-AwsArgs {
    $list = @('--region', $Region)
    if ($AwsProfile) { $list += @('--profile', $AwsProfile) }
    return $list
}

function Assert-Ok([string]$What) {
    if ($LASTEXITCODE -ne 0) { throw "$What failed (exit code $LASTEXITCODE)." }
}

# Returns one output of the stack
function Get-StackOutput([string]$Key) {
    $value = aws cloudformation describe-stacks --stack-name $StackName --output text @(Get-AwsArgs) `
        --query "Stacks[0].Outputs[?OutputKey=='$Key'].OutputValue"
    Assert-Ok "Reading the stack $StackName (is the demo deployed in $($Region)?)"
    if (-not $value -or $value -eq 'None') { throw "The stack $StackName has no output named $Key." }
    return "$value".Trim()
}

# Returns the physical ID (name) of a resource of the stack, for example the alarm, or the
# CodeDeploy application and deployment group that SAM creates
function Get-StackResource([string]$LogicalId) {
    $value = aws cloudformation describe-stack-resource --stack-name $StackName --logical-resource-id $LogicalId `
        --query 'StackResourceDetail.PhysicalResourceId' --output text @(Get-AwsArgs)
    Assert-Ok "Reading the resource $LogicalId of $StackName (is the demo deployed in $($Region)?)"
    return "$value".Trim()
}

# Returns the IDs of the deployments of the demo's deployment group
function Get-Deployments([string[]]$Options) {
    $ids = aws deploy list-deployments --application-name (Get-StackResource 'ServerlessDeploymentApplication') `
        --deployment-group-name (Get-StackResource 'FortuneFunctionDeploymentGroup') `
        --query 'deployments' --output text @Options @(Get-AwsArgs)
    Assert-Ok 'Listing the CodeDeploy deployments'
    return @("$ids" -split '\s+' | Where-Object { $_ -and $_ -ne 'None' })
}

# Returns "CODE<tab>message" of a deployment that CodeDeploy stopped since that time because
# of the test hook (HOOK_EXECUTION_FAILURE) or the alarm (ALARM_ACTIVE), or '' if none
function Get-StopReason([string]$Since) {
    try {
        $ids = Get-Deployments @('--create-time-range', "start=$Since")
        if (-not $ids) { return '' }
        $reason = aws deploy batch-get-deployments --deployment-ids @ids --output text @(Get-AwsArgs) `
            --query "deploymentsInfo[?errorInformation.code=='HOOK_EXECUTION_FAILURE' || errorInformation.code=='ALARM_ACTIVE'] | [0].[errorInformation.code, errorInformation.message]"
        return "$reason".Trim()
    } catch { return '' }
}
