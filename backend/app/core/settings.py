"""Pydantic v2 settings model backed by environment variables."""

from __future__ import annotations

import json
from pathlib import Path
from typing import Annotated, Literal

from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict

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

    # CORS — NoDecode allows comma-separated values in .env (not only JSON arrays).
    cors_origins: Annotated[list[str], NoDecode] = Field(
        default_factory=lambda: ["http://localhost:3000"]
    )
    cors_allow_credentials: bool = True

    # Trusted hosts — e.g. TRUSTED_HOSTS=localhost,127.0.0.1,192.168.1.42
    trusted_hosts: Annotated[list[str], NoDecode] = Field(
        default_factory=lambda: ["localhost", "127.0.0.1"]
    )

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

    # OpenAI Whisper (optional cloud transcription)
    openai_api_key: str = ""
    whisper_model: str = "whisper-1"
    whisper_timeout_seconds: float = 120.0
    whisper_max_upload_bytes: int = 25 * 1024 * 1024

    # Local speech-to-text — faster-whisper (OpenAI Whisper weights, runs locally).
    # "small" is the minimum recommended size for Hindi + English (Hinglish).
    speech_provider: Literal["auto", "openai", "local"] = "local"
    local_whisper_model: str = "small"
    local_whisper_device: str = "cpu"
    local_whisper_compute_type: str = "int8"
    local_whisper_auto_language: bool = True
    local_whisper_task: Literal["transcribe", "translate"] = "transcribe"
    local_whisper_beam_size: int = 5
    local_whisper_vad_filter: bool = False
    local_whisper_initial_prompt: str = "Conversation in Hindi and English."

    # Ollama + Open WebUI (meeting transcript insights)
    ollama_base_url: str = "http://127.0.0.1:11434"
    ollama_model: str = "llama3.2"
    ollama_timeout_seconds: float = 180.0
    open_web_ui_url: str = "http://localhost:3000"

    @field_validator("cors_origins", "trusted_hosts", mode="before")
    @classmethod
    def parse_comma_or_json_list(cls, value: str | list[str] | None) -> list[str]:
        if value is None:
            return []
        if isinstance(value, list):
            return value
        if isinstance(value, str):
            stripped = value.strip()
            if not stripped:
                return []
            if stripped.startswith("["):
                return json.loads(stripped)
            return [item.strip() for item in stripped.split(",") if item.strip()]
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
