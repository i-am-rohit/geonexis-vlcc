"""Report service placeholder."""

from __future__ import annotations

from sqlalchemy.orm import Session


class ReportService:
    """TODO: Manager analytics and exportable reports."""

    def __init__(self, db: Session) -> None:
        self.db = db
