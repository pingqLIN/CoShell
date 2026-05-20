Set-StrictMode -Version Latest

function Get-CoShellRoot {
    return Split-Path -Parent $PSScriptRoot
}

function Get-CoShellVenvPythonPath {
    param(
        [string]$ProjectRoot = (Get-CoShellRoot)
    )

    return Join-Path $ProjectRoot ".venv\Scripts\python.exe"
}

function Get-CoShellPort {
    param(
        [string]$ProjectRoot = (Get-CoShellRoot)
    )

    if ($env:COSHELL_PORT) {
        return [int]$env:COSHELL_PORT
    }

    $registryPath = Join-Path $ProjectRoot "ops\local-ports.json"
    if (Test-Path $registryPath) {
        $registry = Get-Content $registryPath -Raw | ConvertFrom-Json
        if ($registry.ports.sidecar) {
            return [int]$registry.ports.sidecar
        }
    }

    return 31871
}

function Get-CoShellHost {
    if ($env:COSHELL_HOST) {
        return $env:COSHELL_HOST
    }

    return '127.0.0.1'
}

function Get-CoShellServerUrl {
    param(
        [string]$ProjectRoot = (Get-CoShellRoot)
    )

    if ($env:COSHELL_SERVER_URL) {
        return $env:COSHELL_SERVER_URL.TrimEnd('/')
    }

    $hostName = Get-CoShellHost
    $port = Get-CoShellPort -ProjectRoot $ProjectRoot
    return "http://$hostName`:$port"
}

function Test-CoShellVenv {
    param(
        [string]$ProjectRoot = (Get-CoShellRoot)
    )

    $venvPython = Get-CoShellVenvPythonPath -ProjectRoot $ProjectRoot
    $venvConfig = Join-Path $ProjectRoot ".venv\pyvenv.cfg"
    return (Test-Path $venvPython) -and (Test-Path $venvConfig)
}

function Resolve-CoShellPythonCommand {
    param(
        [string]$ProjectRoot = (Get-CoShellRoot)
    )

    if (Test-CoShellVenv -ProjectRoot $ProjectRoot) {
        return Get-CoShellVenvPythonPath -ProjectRoot $ProjectRoot
    }

    $candidates = @(
        @{ FilePath = 'python'; ArgumentList = @() },
        @{ FilePath = 'py'; ArgumentList = @('-3') },
        @{ FilePath = 'python3'; ArgumentList = @() }
    )

    foreach ($candidate in $candidates) {
        try {
            & $candidate.FilePath @($candidate.ArgumentList + '--version') *> $null
            if ($LASTEXITCODE -eq 0) {
                return $candidate
            }
        }
        catch {
        }
    }

    throw "❌ 找不到可用的 Python。請先安裝 Python 3。"
}

function Invoke-CoShellPython {
    param(
        [Parameter(Mandatory)]
        [object]$PythonCommand,
        [Parameter()]
        [string[]]$ArgumentList = @()
    )

    if ($PythonCommand -is [string]) {
        & $PythonCommand @ArgumentList
        return
    }

    & $PythonCommand.FilePath @($PythonCommand.ArgumentList + $ArgumentList)
}

function Install-CoShellVenv {
    param(
        [string]$ProjectRoot = (Get-CoShellRoot),
        [switch]$Force
    )

    $systemPython = Resolve-CoShellPythonCommand -ProjectRoot $ProjectRoot
    $venvDir = Join-Path $ProjectRoot ".venv"
    $requirements = Join-Path $ProjectRoot "requirements.txt"

    if ($Force -and (Test-Path $venvDir)) {
        Remove-Item $venvDir -Recurse -Force
    }

    if (-not (Test-CoShellVenv -ProjectRoot $ProjectRoot)) {
        Write-Host "🐍 建立 Python 虛擬環境..." -ForegroundColor Cyan
        Invoke-CoShellPython -PythonCommand $systemPython -ArgumentList @('-m', 'venv', $venvDir) | Out-Null
    }

    $venvPython = Get-CoShellVenvPythonPath -ProjectRoot $ProjectRoot

    Write-Host "📦 安裝 Python 依賴..." -ForegroundColor Cyan
    & $venvPython -m pip install --upgrade pip | Out-Host
    & $venvPython -m pip install -r $requirements | Out-Host

    return $venvPython
}
