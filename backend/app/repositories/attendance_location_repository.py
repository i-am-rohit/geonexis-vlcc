"""Repository for mid-shift attendance location points."""

from __future__ import annotations

from uuid import UUID

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.entities import AttendanceLocationPoint
from app.repositories.base import BaseRepository


class AttendanceLocationRepository(BaseRepository[AttendanceLocationPoint]):
    def __init__(self, db: Session) -> None:
        super().__init__(db, AttendanceLocationPoint)

    def list_for_checkin(self, checkin_id: UUID) -> list[AttendanceLocationPoint]:
        stmt = (
            select(AttendanceLocationPoint)
            .where(AttendanceLocationPoint.checkin_id == checkin_id)
            .order_by(AttendanceLocationPoint.recorded_at.asc())
        )
        return list(self.db.scalars(stmt).all())

    def list_for_executive(
        self,
        executive_id: UUID,
        *,
        limit: int = 200,
        day_start=None,
        day_end=None,
    ) -> list[AttendanceLocationPoint]:
        stmt = select(AttendanceLocationPoint).where(AttendanceLocationPoint.executive_id == executive_id)
        if day_start is not None:
            stmt = stmt.where(AttendanceLocationPoint.recorded_at >= day_start)
        if day_end is not None:
            stmt = stmt.where(AttendanceLocationPoint.recorded_at < day_end)
        stmt = stmt.order_by(AttendanceLocationPoint.recorded_at.desc()).limit(limit)
        return list(self.db.scalars(stmt).all())

    def latest_for_checkin(self, checkin_id: UUID) -> AttendanceLocationPoint | None:
        stmt = (
            select(AttendanceLocationPoint)
            .where(AttendanceLocationPoint.checkin_id == checkin_id)
            .order_by(AttendanceLocationPoint.recorded_at.desc())
            .limit(1)
        )
        return self.db.scalar(stmt)
