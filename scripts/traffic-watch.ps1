<#
Calls the API without stopping and prints, every 20 calls, which release answered.
Leave it running in a second terminal during a deployment. Stop it with Ctrl+C.

  .\traffic-watch.ps1
  12:03:04   v1  90%   v2  10%   (20 calls)
  Other options: -Url (default: read from the stack), -Batch 20, -Rounds 0 (0 = no end),
  -StackName, -Region (default eu-central-1), -AwsProfile
#>
param(
    [string]$Url = '',
    [ValidateRange(1, 1000)]
    [int]$Batch = 20,
    [int]$Rounds = 0,
    [string]$StackName = 'sam-deploy-strategies-demo',
    [string]$Region = 'eu-central-1',
    [string]$AwsProfile = ''
)
. (Join-Path $PSScriptRoot 'common.ps1')
# Windows PowerShell 5.1 may not offer TLS 1.2 by default, and API Gateway requires it
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

if (-not $Url) { $Url = Get-StackOutput 'ApiEndpoint' }
Write-Host "Calling $Url ($Batch calls per line, Ctrl+C to stop)"

$round = 0
while ($Rounds -eq 0 -or $round -lt $Rounds) {
    $round++
    $answers = foreach ($i in 1..$Batch) {
        # The release that answered, or "error"
        try { (Invoke-RestMethod -Uri $Url -Method Get -UseBasicParsing -TimeoutSec 5).version }
        catch { 'error' }
        Start-Sleep -Milliseconds 200
    }
    $line = (Get-Date).ToString('HH:mm:ss')
    foreach ($group in ($answers | Group-Object | Sort-Object Name)) {
        $line += '  {0,5} {1,3}%' -f $group.Name, [int][math]::Floor($group.Count * 100 / $Batch)
    }
    Write-Host "$line   ($Batch calls)"
}
