"""Notification service placeholder."""

from __future__ import annotations

from sqlalchemy.orm import Session


class NotificationService:
    """TODO: Push/in-app notification delivery."""

    def __init__(self, db: Session) -> None:
        self.db = db
