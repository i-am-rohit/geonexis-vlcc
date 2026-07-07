"""Version endpoint tests."""

from __future__ import annotations

from fastapi.testclient import TestClient


def test_version(client: TestClient) -> None:
    response = client.get("/api/v1/version")
    assert response.status_code == 200
    data = response.json()
    assert data["name"]
    assert data["version"]
    assert data["api_prefix"] == "/api/v1"
