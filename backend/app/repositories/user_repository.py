"""User repository implementation."""

from __future__ import annotations

from sqlalchemy import select
from sqlalchemy.orm import Session, joinedload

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

    def list_executives(self, *, manager_id: UUID | None = None, include_managers: bool = False) -> list[User]:
        """List portal users (executives, and optionally managers for super admin)."""
        from app.utils.enums import UserRole

        roles = [UserRole.EXECUTIVE.value]
        if include_managers:
            roles.append(UserRole.MANAGER.value)

        stmt = select(User).where(
            User.role.in_(roles),
            User.is_deleted.is_(False),
        )
        if manager_id is not None:
            stmt = stmt.where(User.manager_id == manager_id)
        stmt = stmt.options(joinedload(User.manager)).order_by(User.role, User.full_name)
        return list(self.db.scalars(stmt).all())

    def get_active_by_id(self, user_id: UUID) -> User | None:
        user = self.get_by_id(user_id)
        if not user or user.is_deleted:
            return None
        return user

    def get_by_id_with_manager(self, user_id: UUID) -> User | None:
        stmt = (
            select(User)
            .options(joinedload(User.manager))
            .where(User.id == user_id, User.is_deleted.is_(False))
        )
        return self.db.scalar(stmt)
