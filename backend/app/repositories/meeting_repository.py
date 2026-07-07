"""Meeting repository implementation."""

from __future__ import annotations

from datetime import date
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.entities import Meeting
from app.repositories.base import BaseRepository


class MeetingRepository(BaseRepository[Meeting]):
    """Repository for Meeting persistence operations."""

    def __init__(self, db: Session) -> None:
        super().__init__(db, Meeting)

    def list_by_executive(self, executive_id: UUID) -> list[Meeting]:
        stmt = select(Meeting).where(Meeting.executive_id == executive_id)
        return list(self.db.scalars(stmt).all())

    def list_by_date(self, meeting_date: date) -> list[Meeting]:
        stmt = select(Meeting).where(Meeting.meeting_date == meeting_date)
        return list(self.db.scalars(stmt).all())
