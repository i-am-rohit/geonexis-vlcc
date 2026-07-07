"""JWT utilities."""

from __future__ import annotations

from datetime import datetime, timedelta, timezone
from typing import Any

from jose import JWTError, jwt

from app.core.config import get_settings

TOKEN_TYPE_ACCESS = "access"
TOKEN_TYPE_REFRESH = "refresh"


def _create_token(subject: str, role: str, expires_delta: timedelta, token_type: str) -> str:
    settings = get_settings()
    now = datetime.now(timezone.utc)
    payload: dict[str, Any] = {
        "sub": subject,
        "role": role,
        "type": token_type,
        "iat": int(now.timestamp()),
        "exp": int((now + expires_delta).timestamp()),
    }
    return jwt.encode(payload, settings.jwt_secret_key, algorithm=settings.jwt_algorithm)


def create_access_token(subject: str, role: str) -> str:
    """Create a JWT access token."""
    settings = get_settings()
    return _create_token(
        subject=subject,
        role=role,
        expires_delta=timedelta(minutes=settings.jwt_access_token_expire_minutes),
        token_type=TOKEN_TYPE_ACCESS,
    )


def create_refresh_token(subject: str, role: str) -> str:
    """Create a JWT refresh token."""
    settings = get_settings()
    return _create_token(
        subject=subject,
        role=role,
        expires_delta=timedelta(days=settings.jwt_refresh_token_expire_days),
        token_type=TOKEN_TYPE_REFRESH,
    )


def decode_token(token: str) -> dict[str, Any]:
    """Decode and validate a JWT token."""
    settings = get_settings()
    try:
        return jwt.decode(token, settings.jwt_secret_key, algorithms=[settings.jwt_algorithm])
    except JWTError as exc:
        raise ValueError("Invalid token") from exc
