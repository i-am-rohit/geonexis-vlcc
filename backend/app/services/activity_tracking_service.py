"""Record and query user login/logout and attendance activity."""

from __future__ import annotations

from datetime import datetime, timedelta, timezone
from uuid import UUID

from sqlalchemy.orm import Session

from app.models.entities import User, UserActivity
from app.repositories.checkin_repository import CheckInRepository
from app.repositories.user_activity_repository import UserActivityRepository
from app.utils.enums import ActivityType


def _format_user_place(user) -> str | None:
    parts = [part for part in (user.work_location, user.state) if part]
    return ", ".join(parts) if parts else None


class ActivityTrackingService:
    def __init__(self, db: Session) -> None:
        self.db = db
        self.activity_repository = UserActivityRepository(db)
        self.checkin_repository = CheckInRepository(db)

    @staticmethod
    def _day_bounds(now: datetime) -> tuple[datetime, datetime]:
        start = now.replace(hour=0, minute=0, second=0, microsecond=0)
        return start, start + timedelta(days=1)

    def record_activity(
        self,
        user: User,
        activity_type: ActivityType,
        *,
        place_name: str | None = None,
        latitude: float | None = None,
        longitude: float | None = None,
        occurred_at: datetime | None = None,
    ) -> UserActivity:
        now = occurred_at or datetime.now(timezone.utc)
        place = place_name or _format_user_place(user)
        if place and len(place) > 120:
            place = place[:117] + "..."
        activity = UserActivity(
            user_id=user.id,
            activity_type=activity_type.value,
            place_name=place,
            latitude=latitude,
            longitude=longitude,
            occurred_at=now,
        )
        self.db.add(activity)
        return activity

    def record_login(self, user: User) -> None:
        now = datetime.now(timezone.utc)
        user.last_login = now
        day_start, day_end = self._day_bounds(now)
        if not self.activity_repository.exists_for_user_on_day(
            user.id, ActivityType.LOGIN.value, day_start, day_end
        ):
            self.record_activity(user, ActivityType.LOGIN, occurred_at=now)
        self.db.add(user)
        self.db.commit()

    def record_logout(self, user: User) -> None:
        now = datetime.now(timezone.utc)
        user.last_logout = now
        day_start, day_end = self._day_bounds(now)
        if not self.activity_repository.exists_for_user_on_day(
            user.id, ActivityType.LOGOUT.value, day_start, day_end
        ):
            self.record_activity(user, ActivityType.LOGOUT, occurred_at=now)
        self.db.add(user)
        self.db.commit()

    def list_user_activities(
        self,
        user_id: UUID,
        *,
        limit: int = 50,
        day_start=None,
        day_end=None,
    ) -> list[UserActivity]:
        return self.activity_repository.list_for_user(
            user_id, limit=limit, day_start=day_start, day_end=day_end
        )

    def get_latest_checkin(self, executive_id: UUID):
        return self.checkin_repository.get_latest_for_executive(executive_id)

    def list_checkins(self, executive_id: UUID, *, limit: int = 20, day_start=None, day_end=None):
        if day_start is not None and day_end is not None:
            return self.checkin_repository.list_for_executive_between(
                executive_id, day_start=day_start, day_end=day_end, limit=limit
            )
        return self.checkin_repository.list_for_executive(executive_id, limit=limit)

    def close_open_checkin(self, user: User) -> None:
        checkin = self.checkin_repository.get_open_checkin(user.id)
        if not checkin:
            return

        now = datetime.now(timezone.utc)
        checkin.checkout_time = now
        self.db.add(checkin)
        self.record_activity(user, ActivityType.CHECK_OUT)
        self.db.commit()
