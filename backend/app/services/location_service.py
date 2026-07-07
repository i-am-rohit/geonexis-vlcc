"""Location service placeholder."""

from __future__ import annotations

from sqlalchemy.orm import Session


class LocationService:
    """TODO: GPS check-in/out validation and geofencing."""

    def __init__(self, db: Session) -> None:
        self.db = db
