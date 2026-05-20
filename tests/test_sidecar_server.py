import asyncio
import json

from src.sidecar import server


class DummyRequest:
    def __init__(self, payload: dict[str, object]):
        self.payload = payload

    async def json(self) -> dict[str, object]:
        return self.payload


def test_health_handler_reports_ok() -> None:
    response = asyncio.run(server.health_handler(DummyRequest({})))
    payload = json.loads(response.text)

    assert response.status == 200
    assert payload["status"] == "ok"
    assert payload["service"] == "coshell-sidecar"
    assert payload["version"] == "0.1.0"
    assert isinstance(payload["port"], int)


def test_context_handler_updates_buffer() -> None:
    server.server.context_buffer = []

    response = asyncio.run(server.context_handler(DummyRequest({"lines": ["alpha", "beta"]})))

    assert response.status == 200
    assert server.server.get_context() == "alpha\nbeta"


def test_chat_handler_falls_back_without_ai_service() -> None:
    original = server.server.ai_service
    server.server.ai_service = None
    server.server.context_buffer = ["dir", "Get-Process"]

    response = asyncio.run(server.chat_handler(DummyRequest({"query": "help"})))

    server.server.ai_service = original

    assert response.status == 200
    assert '"success": true' in response.text
    assert 'Echo: help' in response.text
