<#
.SYNOPSIS
    Installe toutes les applications du catalogue apps-windows.json avec WinGet.
.PARAMETER Category
    Limite l'installation aux catégories indiquées (nom exact).
.PARAMETER Exclude
    ID WinGet à ignorer.
.PARAMETER IncludeAllDevices
    Installe aussi les applications réservées à un autre appareil (champ "when").
#>
param(
    [string[]]$Category,
    [string[]]$Exclude = @(),
    [switch]$IncludeAllDevices
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Catalog.ps1')

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw 'winget est introuvable. Installe ou mets à jour App Installer depuis le Microsoft Store, puis relance ce script.'
}

$catalog = Get-AppCatalog
$failures = [System.Collections.Generic.List[string]]::new()

foreach ($cat in $catalog.categories) {
    if ($Category -and $Category -notcontains $cat.name) { continue }
    Write-Host "`n=== $($cat.name) ===" -ForegroundColor Cyan

    foreach ($app in $cat.apps) {
        if ($Exclude -contains $app.id) { Write-Host "Ignoré : $($app.name)"; continue }
        if (-not $IncludeAllDevices -and -not (Test-AppApplies $app)) {
            Write-Host "Ignoré (non applicable à ce PC : $($app.when)) : $($app.name)" -ForegroundColor DarkGray
            continue
        }

        Write-Host "`nInstallation de $($app.name) ($($app.id))..."
        $arguments = Get-WingetInstallArguments $app
        & winget @arguments
        $exitCode = $LASTEXITCODE

        if (-not (Test-WingetSuccess $exitCode)) {
            $failures.Add("$($app.name) ($($app.id)) : code de sortie $exitCode")
        }
    }
}

if ($catalog.manual) {
    Write-Host "`nÀ installer manuellement (voir setup\windows\catalogue-applications.md) :" -ForegroundColor Yellow
    foreach ($app in $catalog.manual) { Write-Host " - $($app.name) : $($app.url)" -ForegroundColor Yellow }
}

if ($failures.Count -gt 0) {
    Write-Host "`nÉchecs d'installation :" -ForegroundColor Red
    foreach ($failure in $failures) { Write-Host " - $failure" -ForegroundColor Red }
    exit 1
}

Write-Host "`nToutes les installations WinGet se sont terminées sans erreur." -ForegroundColor Green
