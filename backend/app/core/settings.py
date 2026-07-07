"""Pydantic v2 settings model backed by environment variables."""

from __future__ import annotations

import json
from pathlib import Path
from typing import Literal

from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

from app.core.paths import BACKEND_ROOT


class Settings(BaseSettings):
    """Central configuration for all backend modules."""

    model_config = SettingsConfigDict(
        env_file=str(BACKEND_ROOT / ".env"),
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    # Application
    app_name: str = "Geonexis x VLCC API"
    app_env: Literal["development", "testing", "production"] = "development"
    app_debug: bool = True
    app_version: str = "1.0.0"
    api_v1_prefix: str = "/api/v1"

    # Server
    host: str = "0.0.0.0"
    port: int = 8000

    # Database
    database_url: str = "postgresql+psycopg2://geonexis:geonexis@localhost:5432/geonexis_vlcc"
    db_pool_size: int = 10
    db_max_overflow: int = 20
    db_pool_pre_ping: bool = True
    db_echo: bool = False

    # Security placeholders
    jwt_secret_key: str = "CHANGE_ME_USE_STRONG_RANDOM_SECRET"
    jwt_algorithm: str = "HS256"
    jwt_access_token_expire_minutes: int = 60
    jwt_refresh_token_expire_days: int = 7

    # CORS
    cors_origins: list[str] = Field(default_factory=lambda: ["http://localhost:3000"])
    cors_allow_credentials: bool = True

    # Trusted hosts
    trusted_hosts: list[str] = Field(default_factory=lambda: ["localhost", "127.0.0.1"])

    # Logging
    log_level: str = "INFO"
    log_format: Literal["json", "console"] = "json"
    log_file_path: str = "logs/app.log"
    log_file_max_bytes: int = 10_485_760
    log_file_backup_count: int = 5

    # Paths
    uploads_dir: str = "uploads"
    prompts_dir: str = "prompts"

    # WebSocket placeholder
    ws_heartbeat_interval: int = 30

    @field_validator("cors_origins", "trusted_hosts", mode="before")
    @classmethod
    def parse_comma_or_json_list(cls, value: str | list[str]) -> list[str]:
        if isinstance(value, list):
            return value
        if isinstance(value, str) and value.startswith("["):
            return json.loads(value)
        if isinstance(value, str):
            return [item.strip() for item in value.split(",") if item.strip()]
        return value

    @property
    def backend_root(self) -> Path:
        return BACKEND_ROOT

    @property
    def logs_path(self) -> Path:
        path = self.backend_root / self.log_file_path
        path.parent.mkdir(parents=True, exist_ok=True)
        return path

    @property
    def uploads_path(self) -> Path:
        path = self.backend_root / self.uploads_dir
        path.mkdir(parents=True, exist_ok=True)
        return path

    @property
    def prompts_path(self) -> Path:
        path = self.backend_root / self.prompts_dir
        path.mkdir(parents=True, exist_ok=True)
        return path

    @property
    def is_production(self) -> bool:
        return self.app_env == "production"

    @property
    def is_testing(self) -> bool:
        return self.app_env == "testing"
