"""End-to-end smoke test for the local CoShell sidecar.

This script intentionally uses COSHELL_AI_MODE=mock so it never calls OpenAI.
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request


HOST = "127.0.0.1"
PORT = 31877
BASE_URL = f"http://{HOST}:{PORT}"


def request_json(path: str, payload: dict[str, object] | None = None) -> dict[str, object]:
    data = None
    headers = {}
    if payload is not None:
        data = json.dumps(payload).encode("utf-8")
        headers["Content-Type"] = "application/json"

    request = urllib.request.Request(f"{BASE_URL}{path}", data=data, headers=headers)
    with urllib.request.urlopen(request, timeout=3) as response:
        return json.loads(response.read().decode("utf-8"))


def wait_for_health() -> dict[str, object]:
    deadline = time.monotonic() + 30
    last_error: Exception | None = None

    while time.monotonic() < deadline:
        try:
            return request_json("/health")
        except (urllib.error.URLError, TimeoutError) as exc:
            last_error = exc
            time.sleep(0.5)

    raise RuntimeError(f"sidecar did not become healthy: {last_error}")


def main() -> int:
    env = os.environ.copy()
    env["COSHELL_HOST"] = HOST
    env["COSHELL_PORT"] = str(PORT)
    env["COSHELL_AI_MODE"] = "mock"

    process = subprocess.Popen(
        [sys.executable, "src/sidecar/server.py"],
        cwd=os.getcwd(),
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )

    try:
        health = wait_for_health()
        assert health["status"] == "ok", health
        assert health["service"] == "coshell-sidecar", health
        assert health["port"] == PORT, health

        context = request_json("/api/context", {"lines": ["Get-Process", "Access denied"]})
        assert context["success"] is True, context

        chat = request_json("/api/chat", {"query": "Explain the latest error"})
        assert chat["success"] is True, chat
        assert "[Mock AI]" in str(chat["response"]), chat

        print("sidecar smoke ok")
        return 0
    finally:
        process.terminate()
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait(timeout=5)


if __name__ == "__main__":
    raise SystemExit(main())
