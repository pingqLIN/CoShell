[![CoShell banner](assets/coshell-banner.svg)](assets/coshell-banner.svg)

# CoShell

> 給終端機使用的智慧 context sidecar

![狀態](https://img.shields.io/badge/status-preview-orange) ![平台](https://img.shields.io/badge/platform-Windows-blue) ![Runtime](https://img.shields.io/badge/runtime-PowerShell%207%20%2B%20Python%203.11-2f855a) ![授權](https://img.shields.io/badge/license-MIT-green)

> **[English](README.md)**

保留原生 PowerShell 操作體驗，CoShell 在旁邊加入本機 context sidecar，讓你可以用 `??` 詢問終端機上下文，並可用 mock mode 驗證流程而不呼叫外部模型。

---

## 背景

許多 terminal AI helper 會嘗試取代 shell，但在 Windows 上很快會遇到鍵盤處理、terminal emulation、子程序與相容性風險。CoShell 採用較窄的路線：PowerShell 保持為主要互動介面，本機 Python sidecar 負責 context、模型設定與 HTTP endpoint。

> **目前方向：** 第一版本主線是 PowerShell module 加本機 sidecar HTTP。舊有 Textual 雙欄 TUI 程式碼保留為實驗素材。

---

## 功能

| 功能 | 狀態 |
|---|---|
| PowerShell `??` helper | 可用 — 將問題送到本機 sidecar |
| 本機 sidecar API | 可用 — `GET /health`、`POST /api/context`、`POST /api/chat` |
| 模型設定 | 可用 — `.env` 加 `Configure-CoShellModel.ps1` |
| Mock mode | 可用 — 不呼叫外部 API 也能驗證 request path |
| Port governance | 可用 — `ops/local-ports.json` 紀錄本機 port 意圖 |
| Transcript watcher | 已存在 — 可用於 context ingestion |
| 雙欄 TUI | 實驗中 — 不是第一版本產品主線 |

---

## 快速開始

1. Clone repository，並在專案根目錄開啟 PowerShell 7。
2. 建立並啟用 Python environment。

   ```powershell
   py -3.11 -m venv .venv
   .\.venv\Scripts\Activate.ps1
   pip install -r requirements.txt
   ```

3. 設定模型。

   ```powershell
   .\scripts\Configure-CoShellModel.ps1
   ```

4. 啟動 CoShell。

   ```powershell
   .\scripts\Start-CoShell.ps1
   ```

5. 在同一個 PowerShell session 詢問。

   ```powershell
   ?? "Explain the latest PowerShell error"
   ```

---

## 模型設定

> **安全提醒：** API key 請放在 `.env` 或 process environment，不要 commit `.env`。

| 設定 | 用途 | 範例 |
|---|---|---|
| `OPENAI_API_KEY` | 真實 OpenAI 呼叫的 API key | `<your-openai-api-key>` |
| `COSHELL_AI_MODE` | `openai` 或 `mock` | `openai` |
| `COSHELL_OPENAI_MODEL` | OpenAI model id | `gpt-4o-mini` |
| `COSHELL_HOST` | 本機 sidecar host | `127.0.0.1` |
| `COSHELL_PORT` | 本機 sidecar port | `31871` |

查看目前本機設定：

```powershell
.\scripts\Configure-CoShellModel.ps1 -Show
```

切換到 mock mode：

```powershell
.\scripts\Configure-CoShellModel.ps1 -AiMode mock
```

---

## Runtime Modes

| 模式 | 說明 |
|---|---|
| `openai` | 真實模型呼叫 — 需要 `OPENAI_API_KEY` |
| `mock` | 本機 deterministic smoke path — 不呼叫外部模型 |
| PowerShell module | 主要使用者介面 — 提供 `??` 與 session helper |
| Sidecar API | 常駐本機服務 — 提供 health、chat、context endpoint |
| Textual TUI | 實驗性 shell wrapper — 第一版本不列為支援主線 |

---

## 本機 Ports

CoShell 保留 `31870-31879` 作為本機 10-port block。

| 角色 | Port |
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

Repo 內的 port 意圖紀錄在 `ops/local-ports.json`。Machine-local allocation ledger 應留在 repository 外。

---

## 第一版本狀態

| 範圍 | 目前評估 | v1 前應補 |
|---|---|---|
| Core assistant path | sidecar 與 `??` 路徑可用 | 補一個 PowerShell scripted end-to-end check |
| 模型設定 | `.env` 與 helper script 可用 | 補 unsupported model/mode 驗證 |
| Sidecar lifecycle | startup 與 health check 可用 | 改善 shutdown/status command |
| 公開包裝 | 基本 scripts 與 docs 已存在 | 決定以 install script、module 或 package 形式發布 |
| TUI experience | 實驗中 | 除非完成 Windows 測試，否則不放入 v1 |

---

## 重要檔案

| 檔案 | 說明 |
|---|---|
| `scripts/Start-CoShell.ps1` | 啟動本機 sidecar 並匯入 PowerShell module |
| `scripts/Configure-CoShellModel.ps1` | 將本機模型設定寫入 `.env` |
| `src/powershell/CoShell.psm1` | PowerShell command surface，包含 `??` |
| `src/sidecar/server.py` | `aiohttp` sidecar API |
| `src/sidecar/config.py` | host、port、mode、model runtime settings |
| `src/backend/ai_service.py` | OpenAI 與 mock AI service 實作 |
| `ops/local-ports.json` | Repo-tracked local port intent |
| `tests/smoke_sidecar.py` | 不呼叫外部 API 的 sidecar end-to-end smoke |

---

## Manual Commands

執行 tests：

```powershell
.\.venv\Scripts\python.exe -m pytest -q
```

執行 smoke test：

```powershell
.\.venv\Scripts\python.exe tests\smoke_sidecar.py
```

Python compile check：

```powershell
.\.venv\Scripts\python.exe -m compileall main.py src tests
```

PowerShell parse check：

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

## 🤖 AI 輔助開發

本專案開發過程使用 AI 輔助。

| Model | Role |
|---|---|
| OpenAI Codex CLI | 專案 bootstrap、實作、文件與驗證輔助 |

### Human Oversight

- 公開 push 前掃描本機路徑、secrets 與 generated artifacts。
- 針對 sidecar health/chat path 執行 Windows-first smoke test。
- 公開前準備乾淨 snapshot history。
- `.env`、`.venv`、`.clean` 與 cache artifacts 不納入 tracked files。

> ⚠️ **免責聲明：** 作者已盡力審查與驗證 AI 產生的程式碼，但不保證其正確性、安全性或適用於任何特定用途。請自行承擔使用風險。

---

## License

[MIT License](LICENSE)
