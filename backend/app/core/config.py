"""Application environment and bootstrap configuration."""

from __future__ import annotations

import os
from enum import Enum
from functools import lru_cache

from dotenv import load_dotenv

from app.core.paths import BACKEND_ROOT
from app.core.settings import Settings


class AppEnvironment(str, Enum):
    """Supported deployment environments."""

    DEVELOPMENT = "development"
    TESTING = "testing"
    PRODUCTION = "production"


def load_environment() -> None:
    """Load environment variables from .env if present."""
    env_file = BACKEND_ROOT / ".env"
    if env_file.exists():
        load_dotenv(env_file, override=False)
    else:
        load_dotenv(override=False)


@lru_cache
def get_settings() -> Settings:
    """Return cached application settings singleton."""
    load_environment()
    return Settings()


def get_app_env() -> AppEnvironment:
    """Return the current application environment."""
    raw = os.getenv("APP_ENV", AppEnvironment.DEVELOPMENT.value).lower()
    try:
        return AppEnvironment(raw)
    except ValueError:
        return AppEnvironment.DEVELOPMENT


def is_development() -> bool:
    return get_app_env() == AppEnvironment.DEVELOPMENT


def is_testing() -> bool:
    return get_app_env() == AppEnvironment.TESTING


def is_production() -> bool:
    return get_app_env() == AppEnvironment.PRODUCTION
