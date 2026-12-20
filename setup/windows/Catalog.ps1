# Fonctions partagées par les scripts qui lisent apps-windows.json.
# Champs optionnels d'une application :
#   source   : 'winget' (défaut) ou 'msstore'
#   when     : 'arm64' (PC ARM uniquement), 'x64' (PC x64 uniquement) ou 'surface' (Surface uniquement)
#   override : arguments transmis à l'installeur (winget --override)

function Get-AppCatalog {
    $path = Join-Path $PSScriptRoot 'apps-windows.json'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Catalogue introuvable : $path" }
    $catalog = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not $catalog.categories) { throw "Le catalogue ne contient aucune catégorie : $path" }
    return $catalog
}

function Get-AppSource($App) {
    if ($App.source) { return [string]$App.source }
    return 'winget'
}

$script:machineIsSurface = $null
function Test-AppApplies($App) {
    switch ([string]$App.when) {
        '' { return $true }
        'arm64' { return $env:PROCESSOR_ARCHITECTURE -eq 'ARM64' }
        'x64' { return $env:PROCESSOR_ARCHITECTURE -eq 'AMD64' }
        'surface' {
            if ($null -eq $script:machineIsSurface) {
                $system = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue
                # Ex. : Model = « Microsoft Surface Pro, 11th Edition », SystemFamily = « Surface »
                $script:machineIsSurface = [string]$system.Model -like '*Surface*' -or [string]$system.SystemFamily -like '*Surface*'
            }
            return $script:machineIsSurface
        }
        default { return $true }
    }
}

function Get-WingetInstallArguments($App) {
    $arguments = @(
        'install', '--id', [string]$App.id, '--exact', '--source', (Get-AppSource $App),
        '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity'
    )
    if ($App.override) { $arguments += @('--override', [string]$App.override) }
    else { $arguments += '--silent' }
    return $arguments
}

# 0 = installé ; les autres codes signifient « déjà installé / à jour » ou « redémarrage requis ».
$script:WingetSuccessCodes = @(
    0,
    -1978335189, # 0x8A15002B : aucune mise à jour applicable (déjà installé)
    -1978335135, # 0x8A150061 : paquet déjà installé
    -1978334967, # 0x8A150109 : installé, redémarrage requis
    3010         # installé, redémarrage requis (MSI)
)
function Test-WingetSuccess([int]$ExitCode) { return $script:WingetSuccessCodes -contains $ExitCode }
