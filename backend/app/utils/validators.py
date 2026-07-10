"""Input validation helpers."""

from __future__ import annotations

import re
from typing import Annotated
from uuid import UUID

from pydantic import BeforeValidator

EMAIL_PATTERN = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
PHONE_PATTERN = re.compile(r"^\+?[0-9]{10,15}$")
PASSWORD_STRONG_PATTERN = re.compile(
    r"^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^\w\s]).{8,64}$"
)


def is_valid_email(value: str) -> bool:
    """Validate email format."""
    return bool(EMAIL_PATTERN.match(value.strip()))


def parse_dev_email(value: str) -> str:
    """Validate email syntax; allow dev domains like .local used in seed users."""
    normalized = value.strip().lower()
    if not is_valid_email(normalized):
        raise ValueError("Invalid email address")
    return normalized


DevEmailStr = Annotated[str, BeforeValidator(parse_dev_email)]


def normalize_phone(value: str) -> str:
    """Strip non-digit characters from phone numbers."""
    return re.sub(r"\D", "", value)


def is_valid_phone(value: str) -> bool:
    """Validate phone format (10-15 digits, optional + prefix)."""
    return bool(PHONE_PATTERN.match(value.strip()))


def is_strong_password(value: str) -> bool:
    """Validate strong password requirements."""
    return bool(PASSWORD_STRONG_PATTERN.match(value))


def is_valid_uuid(value: str) -> bool:
    """Validate UUID string."""
    try:
        UUID(value)
        return True
    except ValueError:
        return False
