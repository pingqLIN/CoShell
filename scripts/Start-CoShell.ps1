<#
.SYNOPSIS
    啟動 Co-Shell 雙視窗模式。
.DESCRIPTION
    穩健地啟動 Co-Shell：
    1. 依 ops/local-ports.json 或 COSHELL_PORT 檢查 sidecar port 佔用情況。
    2. 找出可用的 Python，必要時沿用既有 .venv。
    3. 啟動 sidecar，等待健康檢查成功。
    4. 載入 PowerShell 模組並連線。
#>
param(
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'CoShell.Common.ps1')

$ProjectRoot = Get-CoShellRoot
$Port = Get-CoShellPort -ProjectRoot $ProjectRoot
$HostName = Get-CoShellHost
$ServerScript = Join-Path $ProjectRoot "src\sidecar\server.py"
$ModulePath = Join-Path $ProjectRoot "src\powershell\CoShell.psm1"
$ServerBaseUrl = Get-CoShellServerUrl -ProjectRoot $ProjectRoot
$ServerUrl = "$ServerBaseUrl/health"

function Test-CoShellServerHealth {
    try {
        $response = Invoke-RestMethod -Uri $ServerUrl -Method Get -TimeoutSec 2 -ErrorAction Stop
        return ($response.status -eq 'ok') -and ($response.service -eq 'coshell-sidecar')
    }
    catch {
        return $false
    }
}

function Wait-CoShellServer {
    param(
        [int]$TimeoutSeconds = 15
    )

    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)

    while ((Get-Date) -lt $deadline) {
        if (Test-CoShellServerHealth) {
            return $true
        }

        Start-Sleep -Milliseconds 500
    }

    return $false
}

function Test-CoShellOwnedProcess {
    param(
        [Parameter(Mandatory)]
        [int]$ProcessId
    )

    $processInfo = Get-CimInstance Win32_Process -Filter "ProcessId = $ProcessId" -ErrorAction SilentlyContinue
    if (-not $processInfo) {
        return $false
    }

    $commandLine = [string]$processInfo.CommandLine
    if ([string]::IsNullOrWhiteSpace($commandLine)) {
        return $false
    }

    $normalizedCommand = $commandLine.ToLowerInvariant()
    $normalizedScript = $ServerScript.ToLowerInvariant()
    $normalizedRoot = $ProjectRoot.ToLowerInvariant()

    return $normalizedCommand.Contains($normalizedScript) -or (
        $normalizedCommand.Contains('src\sidecar\server.py') -and
        $normalizedCommand.Contains($normalizedRoot)
    )
}

function Stop-CoShellConflictingProcess {
    param(
        [switch]$Force
    )

    Write-Host "🔍 檢查 Port $Port 狀態..." -ForegroundColor Cyan

    $tcpConnections = Get-NetTCPConnection -LocalPort $Port -ErrorAction SilentlyContinue

    if (-not $tcpConnections) {
        Write-Host "✅ Port $Port 空閒" -ForegroundColor Green
        return
    }

    if (Test-CoShellServerHealth) {
        Write-Host "♻️  偵測到既有 CoShell Sidecar，沿用現有程序。" -ForegroundColor Green
        return
    }

    $processIds = $tcpConnections | Select-Object -ExpandProperty OwningProcess -Unique

    foreach ($processId in $processIds) {
        $process = Get-Process -Id $processId -ErrorAction SilentlyContinue
        $processName = if ($process) { $process.ProcessName } else { 'unknown' }

        Write-Warning "⚠️  Port $Port 正被程序佔用: [$processId] $processName"

        if (-not (Test-CoShellOwnedProcess -ProcessId $processId)) {
            throw "❌ Port $Port 被非本專案程序佔用 (PID: $processId, $processName)，請手動排除或改用 COSHELL_PORT。"
        }

        if (-not $Force) {
            $choice = $host.UI.PromptForChoice(
                "衝突檢測",
                "發現舊的 Co-Shell Server (PID: $processId)，是否終止？",
                ([System.Management.Automation.Host.ChoiceDescription[]]@("&Yes", "&No")),
                0
            )

            if ($choice -ne 0) {
                throw "❌ 使用者取消操作，無法啟動 Server。"
            }
        }

        Write-Host "🔪 正在終止 PID $processId ..." -ForegroundColor Yellow
        Stop-Process -Id $processId -Force
    }

    Start-Sleep -Milliseconds 500
}

function Start-CoShellServer {
    param(
        [Parameter(Mandatory)]
        [object]$PythonCommand
    )

    if (Test-CoShellServerHealth) {
        Write-Host "♻️  偵測到既有 Co-Shell Server，沿用現有程序。" -ForegroundColor Green
        return
    }

    Write-Host "🚀 啟動 Co-Shell Server..." -ForegroundColor Cyan
    $env:COSHELL_HOST = $HostName
    $env:COSHELL_PORT = [string]$Port
    $env:COSHELL_SERVER_URL = $ServerBaseUrl

    if ($PythonCommand -is [string]) {
        Start-Process -FilePath $PythonCommand -ArgumentList $ServerScript -WindowStyle Hidden | Out-Null
    }
    else {
        Start-Process -FilePath $PythonCommand.FilePath -ArgumentList @($PythonCommand.ArgumentList + $ServerScript) -WindowStyle Hidden | Out-Null
    }

    Write-Host "⏳ 等待 Server 健康檢查..." -ForegroundColor DarkGray

    if (-not (Wait-CoShellServer -TimeoutSeconds 15)) {
        throw "❌ Co-Shell Server 啟動失敗，15 秒內未通過健康檢查。"
    }
}

Stop-CoShellConflictingProcess -Force:$Force
$pythonCommand = Resolve-CoShellPythonCommand -ProjectRoot $ProjectRoot
Start-CoShellServer -PythonCommand $pythonCommand

Write-Host "📦 載入 Co-Shell 模組..." -ForegroundColor Cyan
Import-Module $ModulePath -Force

Write-Host "🔗 連接 Server..." -ForegroundColor Cyan
Start-CoShell

Write-Host ""
Write-Host "✅ 啟動完成！" -ForegroundColor Green
Write-Host "即使右側視窗關閉，只要 Server 還在跑，您仍可使用 ?? 查詢" -ForegroundColor Gray
Write-Host ""
