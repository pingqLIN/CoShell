# LLM Model Configuration

CoShell reads model settings from environment variables. For local use, keep them in `.env`, which is ignored by Git.

## Quick UI

Run the PowerShell configuration helper:

```powershell
.\scripts\Configure-CoShellModel.ps1
```

Show current local settings:

```powershell
.\scripts\Configure-CoShellModel.ps1 -Show
```

Set a model directly:

```powershell
.\scripts\Configure-CoShellModel.ps1 -AiMode openai -Model gpt-4o-mini
```

Use mock mode for testing without an API call:

```powershell
.\scripts\Configure-CoShellModel.ps1 -AiMode mock
```

Restart CoShell after changing model settings because the sidecar reads them at startup.

## Environment Variables

| Variable | Purpose | Example |
| --- | --- | --- |
| `OPENAI_API_KEY` | API key for real OpenAI calls | `<your-openai-api-key>` |
| `COSHELL_AI_MODE` | `openai` or `mock` | `openai` |
| `COSHELL_OPENAI_MODEL` | OpenAI model id | `gpt-4o-mini` |
| `COSHELL_HOST` | Local sidecar host | `127.0.0.1` |
| `COSHELL_PORT` | Local sidecar port | `31871` |

## Manual `.env` Example

```dotenv
OPENAI_API_KEY=<your-openai-api-key>
COSHELL_AI_MODE=openai
COSHELL_OPENAI_MODEL=gpt-4o-mini
COSHELL_HOST=127.0.0.1
COSHELL_PORT=31871
```

## Runtime Path

The sidecar reads `COSHELL_OPENAI_MODEL` in `src/sidecar/config.py`, and `OpenAIService` passes it into the OpenAI request.
