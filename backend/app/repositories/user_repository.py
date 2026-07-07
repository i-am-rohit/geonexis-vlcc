"""User repository implementation."""

from __future__ import annotations

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.entities import User
from app.repositories.base import BaseRepository


class UserRepository(BaseRepository[User]):
    """Repository for User persistence operations."""

    def __init__(self, db: Session) -> None:
        super().__init__(db, User)

    def get_by_email(self, email: str) -> User | None:
        stmt = select(User).where(User.email == email, User.is_deleted.is_(False))
        return self.db.scalar(stmt)

    def get_by_employee_id(self, employee_id: str) -> User | None:
        stmt = select(User).where(User.employee_id == employee_id, User.is_deleted.is_(False))
        return self.db.scalar(stmt)
