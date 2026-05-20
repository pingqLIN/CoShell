[![CoShell banner](assets/coshell-banner.svg)](assets/coshell-banner.svg)

# CoShell

> The smart context sidecar for your terminal

![Status](https://img.shields.io/badge/status-preview-orange) ![Platform](https://img.shields.io/badge/platform-Windows-blue) ![Runtime](https://img.shields.io/badge/runtime-PowerShell%207%20%2B%20Python%203.11-2f855a) ![License](https://img.shields.io/badge/license-MIT-green)

> **[繁體中文版](README.zh-TW.md)**

PowerShell stays native; CoShell adds a local context sidecar that can read terminal context, answer questions through `??`, and run smoke tests without calling an external model.

---

## Background

Terminal AI helpers often try to replace the shell, which quickly creates compatibility risk around keyboard handling, terminal emulation, subprocesses, and Windows-specific behavior. CoShell takes the narrower path: PowerShell remains the interactive shell, while a local Python sidecar handles context, model configuration, and HTTP endpoints.

> **Current direction:** PowerShell module plus local sidecar HTTP is the supported path. The older Textual dual-pane TUI code remains experimental source material.

---

## Features

| Feature | Status |
|---|---|
| PowerShell `??` helper | Usable — sends questions to the local sidecar |
| Local sidecar API | Usable — `GET /health`, `POST /api/context`, `POST /api/chat` |
| Model selection | Usable — `.env` plus `Configure-CoShellModel.ps1` |
| Mock mode | Usable — validates the request path without external API calls |
| Port governance | Usable — tracked local port intent in `ops/local-ports.json` |
| Transcript watcher | Present — available for context ingestion work |
| Dual-pane TUI | Experimental — not the first-version product path |

---

## Quick Start

1. Clone the repository and open PowerShell 7 in the project root.
2. Create and activate a Python environment.

   ```powershell
   py -3.11 -m venv .venv
   .\.venv\Scripts\Activate.ps1
   pip install -r requirements.txt
   ```

3. Configure the model.

   ```powershell
   .\scripts\Configure-CoShellModel.ps1
   ```

4. Start CoShell.

   ```powershell
   .\scripts\Start-CoShell.ps1
   ```

5. Ask from the same PowerShell session.

   ```powershell
   ?? "Explain the latest PowerShell error"
   ```

---

## Model Configuration

> **Security:** Keep API keys in `.env` or the process environment. Do not commit `.env`.

| Setting | Purpose | Example |
|---|---|---|
| `OPENAI_API_KEY` | API key for real OpenAI calls | `<your-openai-api-key>` |
| `COSHELL_AI_MODE` | `openai` or `mock` | `openai` |
| `COSHELL_OPENAI_MODEL` | OpenAI model id | `gpt-4o-mini` |
| `COSHELL_HOST` | Local sidecar host | `127.0.0.1` |
| `COSHELL_PORT` | Local sidecar port | `31871` |

Show current local settings:

```powershell
.\scripts\Configure-CoShellModel.ps1 -Show
```

Switch to mock mode:

```powershell
.\scripts\Configure-CoShellModel.ps1 -AiMode mock
```

---

## Runtime Modes

| Mode | Description |
|---|---|
| `openai` | Real model calls — requires `OPENAI_API_KEY` |
| `mock` | Local deterministic smoke path — no external model call |
| PowerShell module | Primary user surface — exposes `??` and session helpers |
| Sidecar API | Resident local service — handles health, chat, and context endpoints |
| Textual TUI | Experimental shell wrapper — retained but not first-version supported |

---

## Local Ports

CoShell reserves a local 10-port block in `31870-31879`.

| Role | Port |
|---|---:|
| UI | 31870 |
| Sidecar API | 31871 |
| Realtime bridge | 31872 |
| Admin | 31873 |
| Worker | 31874 |
| Console | 31875 |
| Agent bridge | 31876 |
| Test harness | 31877 |
| Docs | 31878 |
| Reserved | 31879 |

Repo-tracked intent lives in `ops/local-ports.json`. Machine-local allocation ledgers should stay outside the repository.

---

## First-Version Readiness

| Area | Current assessment | Before v1 |
|---|---|---|
| Core assistant path | Functional through sidecar and `??` | Add one scripted PowerShell end-to-end check |
| Model configuration | Functional through `.env` and helper script | Add validation for unsupported model/mode values |
| Sidecar lifecycle | Functional startup and health checks | Improve shutdown/status commands |
| Public packaging | Basic scripts and docs present | Decide whether to ship as install script, module, or package |
| TUI experience | Experimental | Keep out of v1 unless it is fully tested on Windows |

---

## Key Files

| File | Description |
|---|---|
| `scripts/Start-CoShell.ps1` | Starts the local sidecar and imports the PowerShell module |
| `scripts/Configure-CoShellModel.ps1` | Writes local model settings to `.env` |
| `src/powershell/CoShell.psm1` | PowerShell command surface, including `??` |
| `src/sidecar/server.py` | `aiohttp` sidecar API |
| `src/sidecar/config.py` | Runtime settings for host, port, mode, and model |
| `src/backend/ai_service.py` | OpenAI and mock AI service implementations |
| `ops/local-ports.json` | Repo-tracked local port intent |
| `tests/smoke_sidecar.py` | End-to-end sidecar smoke test without external API calls |

---

## Manual Commands

Run tests:

```powershell
.\.venv\Scripts\python.exe -m pytest -q
```

Run smoke test:

```powershell
.\.venv\Scripts\python.exe tests\smoke_sidecar.py
```

Compile-check Python files:

```powershell
.\.venv\Scripts\python.exe -m compileall main.py src tests
```

Parse-check PowerShell files:

```powershell
$files = @(
  'scripts\CoShell.Common.ps1',
  'scripts\Start-CoShell.ps1',
  'scripts\Configure-CoShellModel.ps1',
  'src\powershell\CoShell.psm1'
)

foreach ($file in $files) {
  $errors = $null
  [System.Management.Automation.PSParser]::Tokenize((Get-Content $file -Raw), [ref]$errors) | Out-Null
  if ($errors) { throw "$file has parser errors" }
}
```

---

## 🤖 AI-Assisted Development

This project was developed with AI assistance.

| Model | Role |
|---|---|
| OpenAI Codex CLI | Project bootstrap, implementation, documentation, and verification support |

### Human Oversight

- Public push scan for local paths, secrets, and generated artifacts.
- Windows-first smoke test for the sidecar health/chat path.
- Git history prepared for a clean public snapshot before publication.
- `.env`, `.venv`, `.clean`, and cache artifacts kept out of tracked files.

> ⚠️ **Disclaimer:** While the author has made every effort to review and validate the AI-generated code, no guarantee can be made regarding its correctness, security, or fitness for any particular purpose. Use at your own risk.

---

## License

[MIT License](LICENSE)
