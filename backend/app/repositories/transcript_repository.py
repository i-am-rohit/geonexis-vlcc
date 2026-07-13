"""Transcript repository."""

from __future__ import annotations

from uuid import UUID

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.entities import Transcript
from app.repositories.base import BaseRepository


class TranscriptRepository(BaseRepository[Transcript]):
    def __init__(self, db: Session) -> None:
        super().__init__(db, Transcript)

    def get_by_meeting_id(self, meeting_id: UUID) -> Transcript | None:
        stmt = select(Transcript).where(Transcript.meeting_id == meeting_id)
        return self.db.scalar(stmt)
