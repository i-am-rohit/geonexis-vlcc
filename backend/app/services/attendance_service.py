"""Executive attendance operations."""

from __future__ import annotations

from datetime import date, datetime, timedelta, timezone
from math import asin, cos, radians, sin, sqrt
from pathlib import Path
from uuid import uuid4

from fastapi import HTTPException, UploadFile, status
from sqlalchemy.orm import Session

from app.models.entities import AttendanceLocationPoint, CheckIn, User
from app.repositories.attendance_location_repository import AttendanceLocationRepository
from app.repositories.checkin_repository import CheckInRepository
from app.schemas.attendance import (
    AttendanceActionRequest,
    AttendanceHistoryItem,
    AttendanceHistoryResponse,
    AttendanceLocationTrackRequest,
    AttendanceTodayResponse,
)
from app.services.activity_tracking_service import ActivityTrackingService
from app.services.face_recognition_service import FaceRecognitionError, FaceRecognitionService
from app.utils.enums import ActivityType, LocationPointSource, UserRole


class AttendanceService:
    # Deduplicate mid-shift GPS noise (meters).
    MIN_TRACK_DISTANCE_METERS = 75.0
    # Half-hour in-route samples for manager visibility.
    MIN_TRACK_INTERVAL_SECONDS = 1800

    def __init__(
        self,
        db: Session,
        uploads_root: Path,
        uploads_url_prefix: str = "/uploads",
        face_service: FaceRecognitionService | None = None,
    ) -> None:
        self.db = db
        self.checkins = CheckInRepository(db)
        self.locations = AttendanceLocationRepository(db)
        self.activity_tracking = ActivityTrackingService(db)
        self.uploads_root = uploads_root
        self.uploads_url_prefix = uploads_url_prefix.rstrip("/")
        self.face_service = face_service or FaceRecognitionService()

    def _day_bounds(self, now: datetime) -> tuple[datetime, datetime]:
        start = now.replace(hour=0, minute=0, second=0, microsecond=0)
        return start, start + timedelta(days=1)

    def _assert_executive(self, user: User) -> None:
        if user.role != UserRole.EXECUTIVE.value:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Only executives can use attendance")

    def _build_selfie_url(self, path: str | None) -> str | None:
        if not path:
            return None
        return f"{self.uploads_url_prefix}/{path}".replace("\\", "/")

    @staticmethod
    def _haversine_meters(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
        r = 6371000.0
        phi1, phi2 = radians(lat1), radians(lat2)
        d_phi = radians(lat2 - lat1)
        d_lambda = radians(lon2 - lon1)
        a = sin(d_phi / 2) ** 2 + cos(phi1) * cos(phi2) * sin(d_lambda / 2) ** 2
        return 2 * r * asin(sqrt(a))

    def _add_location_point(
        self,
        *,
        checkin: CheckIn,
        user: User,
        latitude: float | None,
        longitude: float | None,
        place_name: str | None,
        source: LocationPointSource,
        recorded_at: datetime,
        record_activity: bool = False,
    ) -> AttendanceLocationPoint | None:
        if latitude is None or longitude is None:
            return None

        point = AttendanceLocationPoint(
            checkin_id=checkin.id,
            executive_id=user.id,
            latitude=latitude,
            longitude=longitude,
            place_name=place_name,
            source=source.value,
            recorded_at=recorded_at,
        )
        self.db.add(point)

        if record_activity:
            self.activity_tracking.record_activity(
                user,
                ActivityType.LOCATION,
                place_name=place_name,
                latitude=latitude,
                longitude=longitude,
                occurred_at=recorded_at,
            )
        return point

    async def save_selfie(self, selfie: UploadFile) -> str:
        now = datetime.now(timezone.utc)
        ext = Path(selfie.filename or "selfie.jpg").suffix.lower() or ".jpg"
        relative_dir = Path("attendance") / f"{now.year:04d}" / f"{now.month:02d}"
        full_dir = self.uploads_root / relative_dir
        full_dir.mkdir(parents=True, exist_ok=True)
        filename = f"{uuid4().hex}{ext}"
        destination = full_dir / filename
        content = await selfie.read()
        if not content:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Empty selfie upload")
        destination.write_bytes(content)
        return str(relative_dir / filename)

    def _save_selfie_bytes(self, content: bytes, *, filename: str | None = None) -> str:
        now = datetime.now(timezone.utc)
        ext = Path(filename or "selfie.jpg").suffix.lower() or ".jpg"
        relative_dir = Path("attendance") / f"{now.year:04d}" / f"{now.month:02d}"
        full_dir = self.uploads_root / relative_dir
        full_dir.mkdir(parents=True, exist_ok=True)
        destination = full_dir / f"{uuid4().hex}{ext}"
        destination.write_bytes(content)
        return str(relative_dir / destination.name).replace("\\", "/")

    def _verify_registered_face(self, user: User, selfie_bytes: bytes) -> None:
        if not user.face_embedding_path:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Face registration required before attendance",
            )
        try:
            reference_bytes = self.face_service.load_reference_bytes(self.uploads_root, user.face_embedding_path)
            if not self.face_service.faces_match(reference_bytes, selfie_bytes):
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Selfie does not match your registered face",
                )
        except FaceRecognitionError as exc:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    def _verify_checkout_face(self, checkin: CheckIn, checkout_bytes: bytes) -> None:
        if not checkin.selfie_path:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Missing check-in selfie for verification",
            )
        try:
            checkin_bytes = (self.uploads_root / checkin.selfie_path).read_bytes()
            if not self.face_service.faces_match(checkin_bytes, checkout_bytes):
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Check-out selfie does not match check-in selfie",
                )
        except FaceRecognitionError as exc:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
        except FileNotFoundError as exc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Check-in selfie file missing for verification",
            ) from exc

    def checkin(
        self,
        user: User,
        payload: AttendanceActionRequest,
        selfie_bytes: bytes,
        *,
        selfie_filename: str | None = None,
    ) -> AttendanceTodayResponse:
        self._assert_executive(user)
        self._verify_registered_face(user, selfie_bytes)

        now = datetime.now(timezone.utc)
        day_start, day_end = self._day_bounds(now)
        existing = self.checkins.get_today_for_executive(user.id, day_start=day_start, day_end=day_end)
        if existing:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Already checked in today")

        selfie_path = self._save_selfie_bytes(selfie_bytes, filename=selfie_filename)
        checkin = CheckIn(
            executive_id=user.id,
            checkin_time=now,
            latitude=payload.latitude,
            longitude=payload.longitude,
            checkin_place=payload.address,
            selfie_path=selfie_path,
        )
        self.db.add(checkin)
        self.db.flush()
        self._add_location_point(
            checkin=checkin,
            user=user,
            latitude=payload.latitude,
            longitude=payload.longitude,
            place_name=payload.address,
            source=LocationPointSource.CHECK_IN,
            recorded_at=now,
        )
        self.activity_tracking.record_activity(
            user,
            ActivityType.CHECK_IN,
            place_name=payload.address,
            latitude=payload.latitude,
            longitude=payload.longitude,
            occurred_at=now,
        )
        self.db.commit()
        self.db.refresh(checkin)
        return self._to_today_response(checkin, now)

    def checkout(
        self,
        user: User,
        payload: AttendanceActionRequest,
        *,
        selfie_bytes: bytes,
        selfie_filename: str | None = None,
    ) -> AttendanceTodayResponse:
        self._assert_executive(user)
        now = datetime.now(timezone.utc)
        day_start, day_end = self._day_bounds(now)
        checkin = self.checkins.get_today_for_executive(user.id, day_start=day_start, day_end=day_end)
        if not checkin:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Check-in required before checkout")
        if checkin.checkout_time is not None:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Already checked out today")

        self._verify_checkout_face(checkin, selfie_bytes)
        selfie_path = self._save_selfie_bytes(selfie_bytes, filename=selfie_filename)

        checkin.checkout_time = now
        checkin.checkout_place = payload.address
        if payload.latitude is not None:
            checkin.checkout_latitude = payload.latitude
        if payload.longitude is not None:
            checkin.checkout_longitude = payload.longitude
        checkin.checkout_selfie_path = selfie_path

        self.db.add(checkin)
        self._add_location_point(
            checkin=checkin,
            user=user,
            latitude=payload.latitude,
            longitude=payload.longitude,
            place_name=payload.address,
            source=LocationPointSource.CHECK_OUT,
            recorded_at=now,
        )
        self.activity_tracking.record_activity(
            user,
            ActivityType.CHECK_OUT,
            place_name=payload.address,
            latitude=payload.latitude,
            longitude=payload.longitude,
            occurred_at=now,
        )
        self.db.commit()
        self.db.refresh(checkin)
        return self._to_today_response(checkin, now)

    def track_location(self, user: User, payload: AttendanceLocationTrackRequest) -> AttendanceTodayResponse:
        """Record a mid-shift place while the executive is checked in."""
        self._assert_executive(user)
        now = datetime.now(timezone.utc)
        day_start, day_end = self._day_bounds(now)
        checkin = self.checkins.get_today_for_executive(user.id, day_start=day_start, day_end=day_end)
        if not checkin:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Check-in required before location tracking")
        if checkin.checkout_time is not None:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Already checked out today")

        latest = self.locations.latest_for_checkin(checkin.id)
        if latest is not None:
            elapsed = (now - latest.recorded_at).total_seconds()
            distance = self._haversine_meters(
                float(latest.latitude),
                float(latest.longitude),
                payload.latitude,
                payload.longitude,
            )
            if elapsed < self.MIN_TRACK_INTERVAL_SECONDS and distance < self.MIN_TRACK_DISTANCE_METERS:
                # Deduplicate near-identical samples.
                return self._to_today_response(checkin, now)

        self._add_location_point(
            checkin=checkin,
            user=user,
            latitude=payload.latitude,
            longitude=payload.longitude,
            place_name=payload.address,
            source=LocationPointSource.TRACK,
            recorded_at=now,
            record_activity=True,
        )
        self.db.commit()
        self.db.refresh(checkin)
        return self._to_today_response(checkin, now)

    def today(self, user: User) -> AttendanceTodayResponse:
        self._assert_executive(user)
        now = datetime.now(timezone.utc)
        day_start, day_end = self._day_bounds(now)
        checkin = self.checkins.get_today_for_executive(user.id, day_start=day_start, day_end=day_end)
        if not checkin:
            return AttendanceTodayResponse(status="not_checked_in")
        return self._to_today_response(checkin, now)

    def history(
        self,
        user: User,
        *,
        limit: int = 10,
        from_date: date | None = None,
        to_date: date | None = None,
    ) -> AttendanceHistoryResponse:
        self._assert_executive(user)
        now = datetime.now(timezone.utc)
        today = now.date()

        if from_date is None and to_date is None:
            from_date = today.replace(day=1)
            to_date = today
        elif from_date is None:
            from_date = to_date.replace(day=1) if to_date else today.replace(day=1)
        elif to_date is None:
            to_date = today

        if from_date > to_date:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="from_date must be on or before to_date",
            )

        limit = max(1, min(limit, 100))
        range_start = datetime.combine(from_date, datetime.min.time(), tzinfo=timezone.utc)
        range_end = datetime.combine(to_date + timedelta(days=1), datetime.min.time(), tzinfo=timezone.utc)

        rows = self.checkins.list_for_executive_between(
            user.id,
            day_start=range_start,
            day_end=range_end,
            limit=200,
        )
        records: list[AttendanceHistoryItem] = []
        for checkin in rows[:limit]:
            records.append(self._to_history_item(checkin, now))

        return AttendanceHistoryResponse(
            records=records,
            from_date=from_date,
            to_date=to_date,
            limit=limit,
        )

    def _history_status(self, checkin: CheckIn, now: datetime) -> str:
        if checkin.checkout_time is None:
            return "checked_in"
        seconds = int((checkin.checkout_time - checkin.checkin_time).total_seconds())
        if seconds < 4 * 3600:
            return "half_day"
        return "present"

    def _to_history_item(self, checkin: CheckIn, now: datetime) -> AttendanceHistoryItem:
        if checkin.checkout_time:
            elapsed = max(int((checkin.checkout_time - checkin.checkin_time).total_seconds()), 0)
        else:
            elapsed = max(int((now - checkin.checkin_time).total_seconds()), 0)

        record_date = checkin.checkin_time.astimezone(timezone.utc).date()
        return AttendanceHistoryItem(
            id=checkin.id,
            date=record_date,
            checkin_time=checkin.checkin_time,
            checkout_time=checkin.checkout_time,
            total_working_seconds=elapsed,
            status=self._history_status(checkin, now),
            checkin_place=checkin.checkin_place,
            checkout_place=checkin.checkout_place,
        )

    def _to_today_response(self, checkin: CheckIn, now: datetime) -> AttendanceTodayResponse:
        if checkin.checkout_time:
            status_value = "completed"
            elapsed = int((checkin.checkout_time - checkin.checkin_time).total_seconds())
        else:
            status_value = "checked_in"
            elapsed = int((now - checkin.checkin_time).total_seconds())

        return AttendanceTodayResponse(
            status=status_value,
            selfie_url=self._build_selfie_url(checkin.selfie_path),
            login_time=checkin.checkin_time,
            login_place=checkin.checkin_place,
            logout_time=checkin.checkout_time,
            logout_place=checkin.checkout_place,
            total_working_seconds=max(elapsed, 0),
        )
