<#
.SYNOPSIS
    Configure the CoShell LLM provider mode and OpenAI model.
.DESCRIPTION
    Writes local settings to `.env` without touching secrets unless values are
    explicitly provided. Restart the sidecar after changing model settings.
.EXAMPLE
    .\scripts\Configure-CoShellModel.ps1
    .\scripts\Configure-CoShellModel.ps1 -Model gpt-4o-mini
    .\scripts\Configure-CoShellModel.ps1 -AiMode mock
#>
[CmdletBinding()]
param(
    [ValidateSet('openai', 'mock')]
    [string]$AiMode,

    [string]$Model,

    [string]$ApiKey,

    [switch]$Show
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'CoShell.Common.ps1')

$ProjectRoot = Get-CoShellRoot
$EnvPath = Join-Path $ProjectRoot '.env'

function Read-CoShellEnvFile {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $values = [ordered]@{}

    if (-not (Test-Path $Path)) {
        return $values
    }

    foreach ($line in Get-Content $Path) {
        if ([string]::IsNullOrWhiteSpace($line) -or $line.TrimStart().StartsWith('#')) {
            continue
        }

        $name, $value = $line -split '=', 2
        if ($name) {
            $values[$name.Trim()] = if ($null -eq $value) { '' } else { $value.Trim() }
        }
    }

    return $values
}

function Write-CoShellEnvFile {
    param(
        [Parameter(Mandatory)]
        [string]$Path,
        [Parameter(Mandatory)]
        [hashtable]$Values
    )

    $orderedNames = @(
        'OPENAI_API_KEY',
        'COSHELL_AI_MODE',
        'COSHELL_OPENAI_MODEL',
        'COSHELL_HOST',
        'COSHELL_PORT'
    )

    $lines = @(
        '# CoShell local runtime settings',
        '# This file is local-only and ignored by Git.'
    )

    foreach ($name in $orderedNames) {
        if ($Values.ContainsKey($name)) {
            $lines += "$name=$($Values[$name])"
        }
    }

    foreach ($name in ($Values.Keys | Where-Object { $_ -notin $orderedNames } | Sort-Object)) {
        $lines += "$name=$($Values[$name])"
    }

    Set-Content -Path $Path -Value $lines -Encoding utf8
}

function Show-CoShellModelSettings {
    param(
        [Parameter(Mandatory)]
        [hashtable]$Values
    )

    $displayApiKey = if ($Values['OPENAI_API_KEY']) { '<set>' } else { '<not set>' }
    Write-Host ""
    Write-Host "CoShell model settings" -ForegroundColor Cyan
    Write-Host "  COSHELL_AI_MODE       = $($Values['COSHELL_AI_MODE'])"
    Write-Host "  COSHELL_OPENAI_MODEL  = $($Values['COSHELL_OPENAI_MODEL'])"
    Write-Host "  OPENAI_API_KEY        = $displayApiKey"
    Write-Host "  .env                  = $EnvPath" -ForegroundColor DarkGray
    Write-Host ""
}

$values = Read-CoShellEnvFile -Path $EnvPath

if (-not $values.Contains('COSHELL_AI_MODE')) {
    $values['COSHELL_AI_MODE'] = 'openai'
}

if (-not $values.Contains('COSHELL_OPENAI_MODEL')) {
    $values['COSHELL_OPENAI_MODEL'] = 'gpt-4o-mini'
}

if (-not $values.Contains('COSHELL_HOST')) {
    $values['COSHELL_HOST'] = Get-CoShellHost
}

if (-not $values.Contains('COSHELL_PORT')) {
    $values['COSHELL_PORT'] = [string](Get-CoShellPort -ProjectRoot $ProjectRoot)
}

if ($Show) {
    Show-CoShellModelSettings -Values $values
    return
}

if (-not $AiMode) {
    Write-Host ""
    Write-Host "Select AI mode:" -ForegroundColor Cyan
    Write-Host "  1. openai - use OpenAI API"
    Write-Host "  2. mock   - local test mode, no API call"
    $choice = Read-Host "Choice [openai]"

    $AiMode = switch ($choice.Trim().ToLowerInvariant()) {
        '2' { 'mock' }
        'mock' { 'mock' }
        default { 'openai' }
    }
}

$values['COSHELL_AI_MODE'] = $AiMode

if ($AiMode -eq 'openai') {
    if (-not $Model) {
        Write-Host ""
        Write-Host "OpenAI model" -ForegroundColor Cyan
        Write-Host "Current: $($values['COSHELL_OPENAI_MODEL'])"
        Write-Host "Press Enter to keep current, or type a model id such as gpt-4o-mini."
        $typedModel = Read-Host "Model"

        if (-not [string]::IsNullOrWhiteSpace($typedModel)) {
            $Model = $typedModel.Trim()
        }
    }

    if ($Model) {
        $values['COSHELL_OPENAI_MODEL'] = $Model
    }

    if ($ApiKey) {
        $values['OPENAI_API_KEY'] = $ApiKey
    }
    elseif (-not $values['OPENAI_API_KEY']) {
        Write-Host ""
        Write-Host "OPENAI_API_KEY is not set in .env." -ForegroundColor Yellow
        Write-Host "Add it manually to .env or run this script with -ApiKey when appropriate."
    }
}

Write-CoShellEnvFile -Path $EnvPath -Values $values
Show-CoShellModelSettings -Values $values

Write-Host "Restart CoShell for the sidecar to use the new settings." -ForegroundColor Yellow
