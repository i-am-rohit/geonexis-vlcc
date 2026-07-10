"""Check-in repository for field attendance."""

from __future__ import annotations

from uuid import UUID

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.entities import CheckIn
from app.repositories.base import BaseRepository


class CheckInRepository(BaseRepository[CheckIn]):
    def __init__(self, db: Session) -> None:
        super().__init__(db, CheckIn)

    def get_latest_for_executive(self, executive_id: UUID) -> CheckIn | None:
        stmt = (
            select(CheckIn)
            .where(CheckIn.executive_id == executive_id)
            .order_by(CheckIn.checkin_time.desc())
            .limit(1)
        )
        return self.db.scalar(stmt)

    def get_open_checkin(self, executive_id: UUID) -> CheckIn | None:
        stmt = (
            select(CheckIn)
            .where(CheckIn.executive_id == executive_id, CheckIn.checkout_time.is_(None))
            .order_by(CheckIn.checkin_time.desc())
            .limit(1)
        )
        return self.db.scalar(stmt)

    def list_for_executive(self, executive_id: UUID, *, limit: int = 20) -> list[CheckIn]:
        stmt = (
            select(CheckIn)
            .where(CheckIn.executive_id == executive_id)
            .order_by(CheckIn.checkin_time.desc())
            .limit(limit)
        )
        return list(self.db.scalars(stmt).all())

    def get_today_for_executive(self, executive_id: UUID, *, day_start, day_end) -> CheckIn | None:
        stmt = (
            select(CheckIn)
            .where(
                CheckIn.executive_id == executive_id,
                CheckIn.checkin_time >= day_start,
                CheckIn.checkin_time < day_end,
            )
            .order_by(CheckIn.checkin_time.desc())
            .limit(1)
        )
        return self.db.scalar(stmt)

    def list_for_executive_on_day(self, executive_id: UUID, *, day_start, day_end, limit: int = 20) -> list[CheckIn]:
        stmt = (
            select(CheckIn)
            .where(
                CheckIn.executive_id == executive_id,
                CheckIn.checkin_time >= day_start,
                CheckIn.checkin_time < day_end,
            )
            .order_by(CheckIn.checkin_time.desc())
            .limit(limit)
        )
        return list(self.db.scalars(stmt).all())

    def list_for_executive_between(
        self,
        executive_id: UUID,
        *,
        day_start,
        day_end,
        limit: int = 200,
    ) -> list[CheckIn]:
        stmt = (
            select(CheckIn)
            .where(
                CheckIn.executive_id == executive_id,
                CheckIn.checkin_time >= day_start,
                CheckIn.checkin_time < day_end,
            )
            .order_by(CheckIn.checkin_time.desc())
            .limit(limit)
        )
        return list(self.db.scalars(stmt).all())
