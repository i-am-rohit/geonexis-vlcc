"""Pytest configuration and shared fixtures."""

from __future__ import annotations

import pytest
from fastapi.testclient import TestClient

from app.factory import create_app


@pytest.fixture
def client(monkeypatch: pytest.MonkeyPatch) -> TestClient:
    """Provide a test HTTP client with mocked database health."""
    from app.core.config import get_settings

    monkeypatch.setenv("APP_ENV", "testing")
    get_settings.cache_clear()
    monkeypatch.setattr(
        "app.database.init_db.check_database_connection",
        lambda: True,
    )
    monkeypatch.setattr(
        "app.api.v1.endpoints.system.check_database_connection",
        lambda: True,
    )
    app = create_app()
    return TestClient(app)
