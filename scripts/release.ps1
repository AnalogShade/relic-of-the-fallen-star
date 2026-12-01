<#
.SYNOPSIS
    Publie une nouvelle version multiplateforme de Relic of the Fallen Star
    en créant et poussant un tag Git vX.Y.Z.
    GitHub Actions construit ensuite automatiquement les installateurs
    Windows (.exe), macOS (.dmg) et Linux (.AppImage + .tar.gz) et publie la Release.

.EXAMPLE
    .\scripts\release.ps1 0.1.0
    .\scripts\release.ps1          # Propose automatiquement d'incrémenter la dernière version
#>
param(
    [Parameter(Position = 0)]
    [string]$Version
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
Push-Location $repoRoot

try {
    # Vérifie uniquement les fichiers suivis par Git (les dossiers de travail locaux non suivis sont ignorés)
    $status = git status --porcelain --untracked-files=no
    if ($status) {
        Write-Error "Des fichiers suivis par Git contiennent des modifications non commitées. Faites un commit avant de publier une release."
    }

    if (-not $Version) {
        $latestTag = git tag --list "v*" --sort=-v:refname | Select-Object -First 1
        if ($latestTag -match '^v(\d+)\.(\d+)\.(\d+)$') {
            $nextPatch = [int]$Matches[3] + 1
            $suggested = "$($Matches[1]).$($Matches[2]).$nextPatch"
        } else {
            $suggested = "0.1.0"
        }
        $inputVersion = Read-Host "Numéro de version à publier (Entrée pour '$suggested')"
        $Version = if ([string]::IsNullOrWhiteSpace($inputVersion)) { $suggested } else { $inputVersion }
    }

    $cleanVersion = $Version.Trim().TrimStart("v", "V")
    if ($cleanVersion -notmatch '^\d+\.\d+\.\d+$') {
        Write-Error "Format de version invalide '$Version'. Utilisez le format X.Y.Z (ex: 0.1.0)."
    }

    $tag = "v$cleanVersion"
    $existing = git tag --list $tag
    if ($existing) {
        Write-Error "Le tag '$tag' existe déjà."
    }

    $branch = (git rev-parse --abbrev-ref HEAD).Trim()
    Write-Host "Push de la branche '$branch'..." -ForegroundColor Cyan
    git push origin $branch

    Write-Host "Création et push du tag '$tag'..." -ForegroundColor Cyan
    git tag -a $tag -m "Release $tag"
    git push origin $tag

    Write-Host ""
    Write-Host "Tag $tag poussé avec succès !" -ForegroundColor Green
    Write-Host "Suivi du build : https://github.com/AnalogShade/relic-of-the-fallen-star/actions"
    Write-Host "Page Releases  : https://github.com/AnalogShade/relic-of-the-fallen-star/releases"
}
finally {
    Pop-Location
}
