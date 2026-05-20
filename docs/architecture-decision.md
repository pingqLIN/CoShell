# CoShell Architecture Decision

Date: 2026-05-20

## Decision

Use **PowerShell module + local sidecar HTTP** as the main product line.

Keep the Textual dual-pane TUI files as experimental source material only.

## Product Name

- Name: `CoShell`
- Tagline: `The smart context sidecar for your terminal`
- Repo root: project checkout root
- PowerShell module name: `CoShell`
- Python package/module namespace: avoid publishing as bare `coshell` because that name already exists on PyPI.

## Rationale

The value of the project is terminal context capture and AI assistance, not replacing the terminal emulator. Keeping PowerShell as the interactive shell reduces compatibility risk and lets the sidecar focus on API, context, model config, process ownership, and smoke-testable behavior.

## Architecture

- PowerShell owns the user interaction surface.
- Python `aiohttp` sidecar owns local HTTP endpoints.
- Transcript watcher can feed terminal context into the sidecar.
- AI service can run in `openai` mode for real use or `mock` mode for tests.
- Local port intent is tracked in `ops/local-ports.json`.

## Deferred

- Textual TUI stabilization.
- WebSocket or push-based display pane.
- Installer profile mutation hardening beyond the initial process/port guard.
