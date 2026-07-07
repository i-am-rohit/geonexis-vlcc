"""Password hashing and strength validation helpers."""

from __future__ import annotations

from passlib.context import CryptContext

from app.utils.validators import is_strong_password

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")


def hash_password(plain_password: str) -> str:
    """Hash a plaintext password."""
    if not is_strong_password(plain_password):
        raise ValueError(
            "Password must include uppercase, lowercase, number, special char, and be 8-64 chars."
        )
    return pwd_context.hash(plain_password)


def verify_password(plain_password: str, hashed_password: str) -> bool:
    """Verify a plaintext password against a hash."""
    return pwd_context.verify(plain_password, hashed_password)
