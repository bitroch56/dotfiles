# Bootstrap dotfiles - prepare un Windows neuf en une seule commande.
#
# Dans PowerShell, sur le nouveau PC :
#     irm https://raw.githubusercontent.com/bitroch56/dotfiles/main/bootstrap.ps1 | iex
#
# Tout installer sans interface graphique :
#     $env:DOTFILES_UNATTENDED = '1'; irm https://raw.githubusercontent.com/bitroch56/dotfiles/main/bootstrap.ps1 | iex
#
# Autre dossier que %USERPROFILE%\dotfiles :
#     $env:DOTFILES_DIR = 'D:\dotfiles'; irm ... | iex
#
# Ce fichier reste en ASCII sans BOM et sans bloc param() pour fonctionner avec "irm | iex".

function Invoke-DotfilesBootstrap {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    $repo = 'bitroch56/dotfiles'
    $branch = 'main'
    $destination = if ($env:DOTFILES_DIR) { $env:DOTFILES_DIR } else { Join-Path $env:USERPROFILE 'dotfiles' }
    $unattended = $env:DOTFILES_UNATTENDED -eq '1'

    function Write-Step([string]$Message) { Write-Host "==> $Message" -ForegroundColor Cyan }

    # 1. WinGet : livre avec Windows 11, mais parfois pas encore enregistre pour l'utilisateur sur un PC neuf.
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Step 'Enregistrement de WinGet (App Installer)'
        try { Add-AppxPackage -RegisterByFamilyName -MainPackage Microsoft.DesktopAppInstaller_8wekyb3d8bbwe } catch { }
        $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
        if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
            Start-Process 'ms-windows-store://pdp/?ProductId=9NBLGGH4NNS1'
            Write-Host "WinGet est introuvable. Le Microsoft Store s'ouvre sur App Installer : installe-le, puis relance la commande." -ForegroundColor Red
            return
        }
    }
    Write-Step 'Mise a jour des sources WinGet'
    winget source update --disable-interactivity | Out-Null

    # 2. Depot : git pull s'il est deja clone, sinon archive ZIP (Git n'est pas encore installe sur un PC neuf).
    if (Test-Path -LiteralPath (Join-Path $destination '.git')) {
        if (Get-Command git -ErrorAction SilentlyContinue) {
            Write-Step "Mise a jour du depot dans $destination"
            git -C $destination pull --ff-only
        }
    }
    else {
        Write-Step "Telechargement de $repo dans $destination"
        $zip = Join-Path ([IO.Path]::GetTempPath()) "dotfiles-$([guid]::NewGuid().ToString('N')).zip"
        $extract = "$zip-extract"
        Invoke-WebRequest -Uri "https://github.com/$repo/archive/refs/heads/$branch.zip" -OutFile $zip -UseBasicParsing
        Expand-Archive -LiteralPath $zip -DestinationPath $extract -Force
        $root = Get-ChildItem -LiteralPath $extract -Directory | Select-Object -First 1
        New-Item -ItemType Directory -Force -Path $destination | Out-Null
        Copy-Item -Path (Join-Path $root.FullName '*') -Destination $destination -Recurse -Force
        Remove-Item -LiteralPath $zip, $extract -Recurse -Force -ErrorAction SilentlyContinue
    }

    # Les fichiers telecharges portent la marque "provenant d'Internet" : on la retire pour pouvoir les executer.
    Get-ChildItem -LiteralPath $destination -Recurse -File | Unblock-File

    # 3. Installation.
    if ($unattended) {
        Write-Step 'Installation de toutes les applications du catalogue'
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $destination 'setup\windows\Install-Apps.ps1')
    }
    else {
        Write-Step "Ouverture de l'installateur graphique"
        Start-Process -FilePath (Join-Path $destination 'Installer.cmd') -WorkingDirectory $destination
    }
}

Invoke-DotfilesBootstrap
