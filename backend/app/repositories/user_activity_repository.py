"""User activity log repository."""

from __future__ import annotations

from uuid import UUID

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.entities import UserActivity
from app.repositories.base import BaseRepository


class UserActivityRepository(BaseRepository[UserActivity]):
    def __init__(self, db: Session) -> None:
        super().__init__(db, UserActivity)

    def list_for_user(
        self,
        user_id: UUID,
        *,
        limit: int = 50,
        day_start=None,
        day_end=None,
    ) -> list[UserActivity]:
        stmt = select(UserActivity).where(UserActivity.user_id == user_id)
        if day_start is not None:
            stmt = stmt.where(UserActivity.occurred_at >= day_start)
        if day_end is not None:
            stmt = stmt.where(UserActivity.occurred_at < day_end)
        stmt = stmt.order_by(UserActivity.occurred_at.desc()).limit(limit)
        return list(self.db.scalars(stmt).all())
