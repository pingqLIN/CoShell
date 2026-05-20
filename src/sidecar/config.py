"""Runtime configuration for the CoShell sidecar."""

from __future__ import annotations

import json
import os
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[2]
PORT_REGISTRY_PATH = PROJECT_ROOT / "ops" / "local-ports.json"
DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 31871
DEFAULT_MODEL = "gpt-4o-mini"


def get_host() -> str:
    return os.getenv("COSHELL_HOST", DEFAULT_HOST)


def get_port() -> int:
    raw_port = os.getenv("COSHELL_PORT")
    if raw_port:
        return _parse_port(raw_port, "COSHELL_PORT")

    if PORT_REGISTRY_PATH.exists():
        data = json.loads(PORT_REGISTRY_PATH.read_text(encoding="utf-8"))
        sidecar_port = data.get("ports", {}).get("sidecar")
        if sidecar_port is not None:
            return _parse_port(str(sidecar_port), "ops/local-ports.json ports.sidecar")

    return DEFAULT_PORT


def get_ai_mode() -> str:
    return os.getenv("COSHELL_AI_MODE", "openai").strip().lower()


def get_openai_model() -> str:
    return os.getenv("COSHELL_OPENAI_MODEL", DEFAULT_MODEL)


def _parse_port(value: str, source: str) -> int:
    try:
        port = int(value)
    except ValueError as exc:
        raise ValueError(f"{source} must be an integer port, got {value!r}") from exc

    if not 1 <= port <= 65535:
        raise ValueError(f"{source} must be in range 1-65535, got {port}")

    return port
