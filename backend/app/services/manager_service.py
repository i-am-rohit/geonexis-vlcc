"""Manager portal operations: executive roster and account management."""

from __future__ import annotations

from datetime import date
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.auth.password import hash_password
from app.models.entities import User
from app.repositories.user_repository import UserRepository
from app.schemas.user import (
    ActivityDaySummary,
    CreateUserRequest,
    ExecutiveResponse,
    UpdateUserRequest,
    UserActivitySummaryResponse,
    UserTrackResponse,
)
from app.services.activity_tracking_service import ActivityTrackingService
from app.utils.enums import ActivityType, UserRole


class ManagerService:
    """Business logic for manager / super-admin web portal."""

    def __init__(self, db: Session) -> None:
        self.db = db
        self.user_repository = UserRepository(db)
        self.activity_tracking = ActivityTrackingService(db)

    def _to_executive_response(self, user: User) -> ExecutiveResponse:
        manager_name = user.manager.full_name if user.manager else None
        latest_checkin = self.activity_tracking.get_latest_checkin(user.id)
        checkin_time = latest_checkin.checkin_time if latest_checkin else None
        checkout_time = latest_checkin.checkout_time if latest_checkin else None
        is_checked_in = bool(latest_checkin and latest_checkin.checkout_time is None)

        return ExecutiveResponse(
            id=user.id,
            employee_id=user.employee_id,
            full_name=user.full_name,
            email=user.email,
            phone=user.phone,
            role=user.role,
            department=user.department,
            designation=user.designation,
            state=user.state,
            work_location=user.work_location,
            manager_id=user.manager_id,
            manager_name=manager_name,
            is_active=user.is_active,
            last_login=user.last_login,
            last_logout=user.last_logout,
            checkin_time=checkin_time,
            checkout_time=checkout_time,
            is_checked_in=is_checked_in,
            created_at=user.created_at,
        )

    def list_executives(self, actor: User) -> list[ExecutiveResponse]:
        if actor.role == UserRole.SUPER_ADMIN.value:
            users = self.user_repository.list_executives(include_managers=True)
        elif actor.role == UserRole.MANAGER.value:
            users = self.user_repository.list_executives(manager_id=actor.id)
        else:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")
        return [self._to_executive_response(user) for user in users]

    def create_user(self, actor: User, payload: CreateUserRequest) -> ExecutiveResponse:
        if actor.role not in {UserRole.MANAGER.value, UserRole.SUPER_ADMIN.value}:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")

        if payload.role == UserRole.MANAGER.value and actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only super admin can create manager accounts",
            )

        if self.user_repository.get_by_email(payload.email):
            raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Email already exists")
        if self.user_repository.get_by_employee_id(payload.employee_id):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Employee ID already exists",
            )

        manager_id: UUID | None = None
        if payload.role == UserRole.EXECUTIVE.value:
            if actor.role == UserRole.MANAGER.value:
                manager_id = actor.id
            elif payload.manager_id is not None:
                assigned_manager = self.user_repository.get_active_by_id(payload.manager_id)
                if not assigned_manager or assigned_manager.role != UserRole.MANAGER.value:
                    raise HTTPException(
                        status_code=status.HTTP_400_BAD_REQUEST,
                        detail="Assigned manager not found",
                    )
                manager_id = assigned_manager.id

        user = self.user_repository.create(
            employee_id=payload.employee_id,
            full_name=payload.full_name,
            email=payload.email.strip().lower(),
            phone=payload.phone,
            password_hash=hash_password(payload.password),
            role=payload.role,
            department=payload.department,
            designation=payload.designation,
            state=payload.state,
            work_location=payload.work_location,
            manager_id=manager_id,
            is_active=True,
        )
        user = self.user_repository.get_by_id_with_manager(user.id) or user
        return self._to_executive_response(user)

    def _ensure_can_manage_target(self, actor: User, target: User, *, allow_self: bool = False) -> None:
        if not allow_self and target.id == actor.id:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Cannot modify your own account here")

        if actor.role == UserRole.MANAGER.value:
            if target.role != UserRole.EXECUTIVE.value or target.manager_id != actor.id:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Managers can only manage their own executives",
                )
        elif actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")
        elif target.role == UserRole.SUPER_ADMIN.value and target.id != actor.id:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Super admin accounts cannot be modified",
            )

    def update_user(self, actor: User, user_id: UUID, payload: UpdateUserRequest) -> ExecutiveResponse:
        if actor.role not in {UserRole.MANAGER.value, UserRole.SUPER_ADMIN.value}:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")

        target = self.user_repository.get_active_by_id(user_id)
        if not target:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

        self._ensure_can_manage_target(actor, target)

        updates: dict = {}
        if payload.full_name is not None:
            updates["full_name"] = payload.full_name
        if payload.email is not None:
            email = payload.email.strip().lower()
            existing = self.user_repository.get_by_email(email)
            if existing and existing.id != target.id:
                raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Email already exists")
            updates["email"] = email
        if payload.phone is not None:
            updates["phone"] = payload.phone or None
        if payload.department is not None:
            updates["department"] = payload.department or None
        if payload.designation is not None:
            updates["designation"] = payload.designation or None
        if payload.state is not None:
            updates["state"] = payload.state or None
        if payload.work_location is not None:
            updates["work_location"] = payload.work_location or None
        if payload.manager_id is not None and target.role == UserRole.EXECUTIVE.value:
            if actor.role != UserRole.SUPER_ADMIN.value:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Only super admin can reassign executives to managers",
                )
            if payload.manager_id:
                assigned_manager = self.user_repository.get_active_by_id(payload.manager_id)
                if not assigned_manager or assigned_manager.role != UserRole.MANAGER.value:
                    raise HTTPException(
                        status_code=status.HTTP_400_BAD_REQUEST,
                        detail="Assigned manager not found",
                    )
                updates["manager_id"] = assigned_manager.id
            else:
                updates["manager_id"] = None
        if payload.is_active is not None:
            updates["is_active"] = payload.is_active
        if payload.password:
            updates["password_hash"] = hash_password(payload.password)

        if not updates:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="No changes provided")

        self.user_repository.update(target, **updates)
        refreshed = self.user_repository.get_by_id_with_manager(target.id) or target
        return self._to_executive_response(refreshed)

    def delete_user(self, actor: User, user_id: UUID) -> None:
        if actor.role not in {UserRole.MANAGER.value, UserRole.SUPER_ADMIN.value}:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")

        target = self.user_repository.get_active_by_id(user_id)
        if not target:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
        if target.id == actor.id:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Cannot delete your own account")

        if actor.role == UserRole.MANAGER.value:
            if target.role != UserRole.EXECUTIVE.value or target.manager_id != actor.id:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Managers can only delete their own executives",
                )
        elif target.role == UserRole.SUPER_ADMIN.value:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Super admin accounts cannot be deleted",
            )

        self.user_repository.soft_delete(target)

    def get_user_track(self, actor: User, user_id: UUID, *, on_date: date | None = None) -> UserTrackResponse:
        target = self.user_repository.get_by_id_with_manager(user_id)
        if not target or target.is_deleted:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

        if actor.role == UserRole.MANAGER.value:
            if target.role != UserRole.EXECUTIVE.value or target.manager_id != actor.id:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Managers can only track their own executives",
                )
        elif actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")

        from datetime import datetime, timedelta, timezone

        from app.repositories.attendance_location_repository import AttendanceLocationRepository
        from app.schemas.user import AttendanceRoutePlaceItem, CheckInItem, UserActivityItem

        location_repo = AttendanceLocationRepository(self.db)
        filter_date = on_date or datetime.now(timezone.utc).date()
        day_start = datetime.combine(filter_date, datetime.min.time(), tzinfo=timezone.utc)
        day_end = day_start + timedelta(days=1)

        def to_route_item(point) -> AttendanceRoutePlaceItem:
            return AttendanceRoutePlaceItem(
                id=point.id,
                latitude=float(point.latitude),
                longitude=float(point.longitude),
                place_name=point.place_name,
                source=point.source,
                recorded_at=point.recorded_at,
            )

        def half_hour_bucket(value: datetime) -> datetime:
            minute = 0 if value.minute < 30 else 30
            return value.replace(minute=minute, second=0, microsecond=0)

        activities = [
            UserActivityItem(
                id=item.id,
                activity_type=item.activity_type,
                place_name=item.place_name,
                occurred_at=item.occurred_at,
                latitude=float(item.latitude) if item.latitude is not None else None,
                longitude=float(item.longitude) if item.longitude is not None else None,
            )
            for item in self.activity_tracking.list_user_activities(
                target.id, day_start=day_start, day_end=day_end, limit=100
            )
        ]
        checkin_rows = self.activity_tracking.list_checkins(
            target.id, day_start=day_start, day_end=day_end, limit=20
        )
        checkins = [
            CheckInItem(
                id=item.id,
                checkin_time=item.checkin_time,
                checkout_time=item.checkout_time,
                latitude=float(item.latitude) if item.latitude is not None else None,
                longitude=float(item.longitude) if item.longitude is not None else None,
                checkout_latitude=float(item.checkout_latitude) if item.checkout_latitude is not None else None,
                checkout_longitude=float(item.checkout_longitude) if item.checkout_longitude is not None else None,
                checkin_place=item.checkin_place,
                checkout_place=item.checkout_place,
                route_places=[to_route_item(point) for point in location_repo.list_for_checkin(item.id)],
            )
            for item in checkin_rows
        ]

        raw_points = list(
            reversed(
                location_repo.list_for_executive(
                    target.id, day_start=day_start, day_end=day_end, limit=500
                )
            )
        )
        route_places = [to_route_item(point) for point in raw_points]

        # One representative place per half-hour slot during the login window.
        half_hour_map: dict[datetime, object] = {}
        for point in raw_points:
            bucket = half_hour_bucket(point.recorded_at)
            # Keep the latest sample in each half-hour window.
            half_hour_map[bucket] = point
        half_hour_places = [to_route_item(half_hour_map[key]) for key in sorted(half_hour_map.keys())]

        return UserTrackResponse(
            user=self._to_executive_response(target),
            activities=activities,
            checkins=checkins,
            route_places=route_places,
            half_hour_places=half_hour_places,
            filter_date=filter_date,
        )

    def get_user_activity_summary(
        self,
        actor: User,
        user_id: UUID,
        *,
        days: int | None = None,
        from_date: date | None = None,
        to_date: date | None = None,
    ) -> UserActivitySummaryResponse:
        target = self.user_repository.get_by_id_with_manager(user_id)
        if not target or target.is_deleted:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

        if actor.role == UserRole.MANAGER.value:
            if target.role != UserRole.EXECUTIVE.value or target.manager_id != actor.id:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Managers can only track their own executives",
                )
        elif actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")

        from datetime import datetime, timedelta, timezone

        today = datetime.now(timezone.utc).date()
        resolved_to = min(to_date or today, today)
        if from_date is not None:
            resolved_from = from_date
            if resolved_from > resolved_to:
                resolved_from, resolved_to = resolved_to, resolved_from
        elif days is not None:
            window = max(1, min(days, 90))
            resolved_from = resolved_to - timedelta(days=window - 1)
        else:
            resolved_from = resolved_to.replace(day=1)

        range_start = datetime.combine(resolved_from, datetime.min.time(), tzinfo=timezone.utc)
        range_end = datetime.combine(resolved_to + timedelta(days=1), datetime.min.time(), tzinfo=timezone.utc)

        summary_map: dict[date, ActivityDaySummary] = {}
        cursor = resolved_from
        while cursor <= resolved_to:
            summary_map[cursor] = ActivityDaySummary(date=cursor)
            cursor += timedelta(days=1)

        activities = self.activity_tracking.list_user_activities(
            target.id, limit=2000, day_start=range_start, day_end=range_end
        )
        for item in activities:
            day = item.occurred_at.astimezone(timezone.utc).date()
            if day not in summary_map:
                continue
            entry = summary_map[day]
            entry.activity_count += 1
            if item.activity_type == ActivityType.CHECK_IN.value:
                entry.has_check_in = True
            if item.activity_type == ActivityType.CHECK_OUT.value:
                entry.has_check_out = True

        checkins = self.activity_tracking.list_checkins(
            target.id, day_start=range_start, day_end=range_end, limit=200
        )
        for checkin in checkins:
            day = checkin.checkin_time.astimezone(timezone.utc).date()
            if day not in summary_map:
                continue
            entry = summary_map[day]
            entry.has_check_in = True
            if checkin.checkout_time is not None:
                entry.has_check_out = True
            if entry.checkin_time is None or checkin.checkin_time < entry.checkin_time:
                entry.checkin_time = checkin.checkin_time
                entry.checkin_place = checkin.checkin_place
            if checkin.checkout_time and (
                entry.checkout_time is None or checkin.checkout_time > entry.checkout_time
            ):
                entry.checkout_time = checkin.checkout_time
                entry.checkout_place = checkin.checkout_place

        ordered_days: list[ActivityDaySummary] = []
        cursor = resolved_from
        while cursor <= resolved_to:
            ordered_days.append(summary_map[cursor])
            cursor += timedelta(days=1)

        return UserActivitySummaryResponse(
            user=self._to_executive_response(target),
            days=ordered_days,
            from_date=resolved_from,
            to_date=resolved_to,
        )

    def close_checkin(self, actor: User, user_id: UUID) -> ExecutiveResponse:
        target = self.user_repository.get_by_id_with_manager(user_id)
        if not target or target.is_deleted:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

        if actor.role == UserRole.MANAGER.value:
            if target.role != UserRole.EXECUTIVE.value or target.manager_id != actor.id:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Managers can only close check-ins for their own executives",
                )
        elif actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")

        open_checkin = self.activity_tracking.get_latest_checkin(target.id)
        if not open_checkin or open_checkin.checkout_time is not None:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="No active check-in to close")

        self.activity_tracking.close_open_checkin(target)
        refreshed = self.user_repository.get_by_id_with_manager(target.id) or target
        return self._to_executive_response(refreshed)
