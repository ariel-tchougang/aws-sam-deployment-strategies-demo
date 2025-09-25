param(
    [Parameter(Mandatory=$true)]
    [string]$ApiUrl,
    [int]$Count = 200
)

Write-Host "Hitting $ApiUrl $Count times..."

$versions = @()
for ($i = 1; $i -le $Count; $i++) {
    try {
        $response = Invoke-RestMethod -Uri $ApiUrl -Method Get
        $versions += $response.version
        Start-Sleep -Milliseconds 200
    }
    catch {
        Write-Host "Request failed" -ForegroundColor Yellow
    }
}

$versions | Group-Object | Sort-Object Name | ForEach-Object {
    Write-Host "$($_.Count) $($_.Name)"
}