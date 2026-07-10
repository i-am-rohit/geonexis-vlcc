"""Password hashing and strength validation helpers."""

from __future__ import annotations

import bcrypt

from app.utils.validators import is_strong_password


def hash_password(plain_password: str) -> str:
    """Hash a plaintext password."""
    if not is_strong_password(plain_password):
        raise ValueError(
            "Password must include uppercase, lowercase, number, special char, and be 8-64 chars."
        )
    hashed = bcrypt.hashpw(plain_password.encode("utf-8"), bcrypt.gensalt())
    return hashed.decode("utf-8")


def verify_password(plain_password: str, hashed_password: str) -> bool:
    """Verify a plaintext password against a hash."""
    return bcrypt.checkpw(
        plain_password.encode("utf-8"),
        hashed_password.encode("utf-8"),
    )
