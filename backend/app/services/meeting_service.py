"""Meeting service placeholder."""

from __future__ import annotations

from sqlalchemy.orm import Session


class MeetingService:
    """TODO: Meeting lifecycle orchestration."""

    def __init__(self, db: Session) -> None:
        self.db = db
