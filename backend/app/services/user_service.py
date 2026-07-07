"""User service implementation."""

from __future__ import annotations

from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.models.entities import User
from app.repositories.user_repository import UserRepository
from app.utils.validators import is_valid_email, is_valid_phone


class UserService:
    """Business-safe user operations for auth/profile scope."""

    def __init__(self, db: Session) -> None:
        self.db = db
        self.user_repository = UserRepository(db)

    def get_profile(self, user_id: UUID) -> User:
        user = self.user_repository.get_by_id(user_id)  # SQLAlchemy handles UUID conversion.
        if not user or user.is_deleted:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
        return user

    def validate_contact(self, email: str, phone: str | None) -> None:
        if not is_valid_email(email):
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid email")
        if phone and not is_valid_phone(phone):
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid phone")
