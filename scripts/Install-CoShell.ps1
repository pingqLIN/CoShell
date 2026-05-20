<#
.SYNOPSIS
    Install Co-Shell into Windows Terminal and PowerShell profile.
.DESCRIPTION
    This script:
    1. Repairs or creates the local Python environment
    2. Creates a Windows Terminal fragment for Co-Shell
    3. Optionally adds CoShell module import to your PowerShell profile
.EXAMPLE
    .\Install-CoShell.ps1
    .\Install-CoShell.ps1 -NoProfile
    .\Install-CoShell.ps1 -SkipBootstrap
#>
[CmdletBinding()]
param(
    [switch]$NoProfile,
    [switch]$SkipBootstrap,
    [switch]$ForceBootstrap,
    [switch]$Uninstall
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'CoShell.Common.ps1')

$CoShellRoot = Get-CoShellRoot
$FragmentDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\coshell'
$FragmentFile = Join-Path $FragmentDir 'coshell.json'
$ModulePath = Join-Path $CoShellRoot 'src\powershell\CoShell.psm1'
$StartScript = Join-Path $CoShellRoot 'scripts\Start-CoShell.ps1'
$RepairScript = Join-Path $CoShellRoot 'scripts\Repair-CoShell.ps1'

function Write-Status {
    param(
        [string]$Message,
        [string]$Color = 'Cyan'
    )

    Write-Host $Message -ForegroundColor $Color
}

function Install-CoShellBootstrap {
    if ($SkipBootstrap) {
        Write-Status "⏭️ Skipping Python bootstrap (--SkipBootstrap)" Yellow
        return
    }

    Write-Status "🧰 Preparing Python environment..."
    $null = Install-CoShellVenv -ProjectRoot $CoShellRoot -Force:$ForceBootstrap
}

function Install-WTFragment {
    Write-Status "📦 Installing Windows Terminal fragment..."

    if (-not (Test-Path $FragmentDir)) {
        New-Item -ItemType Directory -Path $FragmentDir -Force | Out-Null
    }

    $commandline = "pwsh -NoExit -ExecutionPolicy Bypass -File `"$StartScript`" -Force"
    $fragment = @{
        '$schema' = 'https://aka.ms/terminal-profiles-schema'
        profiles = @(
            @{
                name = 'Co-Shell'
                commandline = $commandline
                startingDirectory = '%USERPROFILE%'
                icon = '🤖'
                tabTitle = 'Co-Shell'
            }
        )
    } | ConvertTo-Json -Depth 10

    $fragment | Out-File -FilePath $FragmentFile -Encoding utf8 -Force
    Write-Status "✅ Fragment installed: $FragmentFile" Green
}

function Install-ProfileEntry {
    if ($NoProfile) {
        Write-Status "⏭️ Skipping PowerShell profile modification (--NoProfile)" Yellow
        return
    }

    Write-Status "📝 Checking PowerShell profile..."

    if (-not (Test-Path $PROFILE)) {
        $profileDir = Split-Path -Parent $PROFILE
        if (-not (Test-Path $profileDir)) {
            New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
        }
        New-Item -ItemType File -Path $PROFILE -Force | Out-Null
    }

    $profileContent = Get-Content $PROFILE -Raw
    $importLine = "Import-Module '$ModulePath' -Force"

    if ($profileContent -like "*$ModulePath*") {
        Write-Status "✅ Profile already contains CoShell import" Green
        return
    }

    $backupPath = "$PROFILE.bak.$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    Copy-Item $PROFILE $backupPath
    Write-Status "📋 Backed up profile to: $backupPath" DarkGray

    Add-Content -Path $PROFILE -Value "`n# Co-Shell AI Assistant`n$importLine"
    Write-Status "✅ Added CoShell import to profile" Green
}

function Uninstall-CoShell {
    Write-Status "🗑️ Uninstalling Co-Shell..." Yellow

    if (Test-Path $FragmentDir) {
        Remove-Item $FragmentDir -Recurse -Force
        Write-Status "✅ Removed Windows Terminal fragment" Green
    }

    if (Test-Path $PROFILE) {
        $content = Get-Content $PROFILE -Raw
        if ($content -like "*CoShell*") {
            Write-Status "⚠️ Please manually remove CoShell lines from: $PROFILE" Yellow
        }
    }

    $tempLog = Join-Path $env:TEMP 'coshell_session.log'
    if (Test-Path $tempLog) {
        Remove-Item $tempLog -Force
        Write-Status "✅ Removed temp files" Green
    }

    Write-Status "💡 如需移除虛擬環境，可另外刪除: $(Join-Path $CoShellRoot '.venv')" DarkGray
    Write-Status "👋 Co-Shell uninstalled" Cyan
}

if ($Uninstall) {
    Uninstall-CoShell
    return
}

Write-Host ""
Write-Host "╔══════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║       Co-Shell Installer v1.1        ║" -ForegroundColor Cyan
Write-Host "╚══════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

Install-CoShellBootstrap
Install-WTFragment
Install-ProfileEntry

Write-Host ""
Write-Status "🎉 Installation complete!" Green
Write-Host ""
Write-Host "Next steps:" -ForegroundColor White
Write-Host "  1. Run: pwsh -ExecutionPolicy Bypass -File `"$RepairScript`" -Force   (optional rebuild)" -ForegroundColor DarkGray
Write-Host "  2. Run: pwsh -ExecutionPolicy Bypass -File `"$StartScript`" -Force" -ForegroundColor DarkGray
Write-Host "  3. Or open the 'Co-Shell' Windows Terminal profile" -ForegroundColor DarkGray
Write-Host ""
