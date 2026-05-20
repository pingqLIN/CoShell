<#
.SYNOPSIS
    修復或重建 Co-Shell 的 Python 環境。
.DESCRIPTION
    建立或重建 `.venv`，然後安裝 `requirements.txt` 中的依賴。
#>
[CmdletBinding()]
param(
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'CoShell.Common.ps1')

$projectRoot = Get-CoShellRoot
$venvPython = Install-CoShellVenv -ProjectRoot $projectRoot -Force:$Force

Write-Host ""
Write-Host "✅ Python 環境已就緒" -ForegroundColor Green
Write-Host "   使用解譯器: $venvPython" -ForegroundColor DarkGray
Write-Host ""
