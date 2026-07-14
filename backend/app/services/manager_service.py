"""Manager portal operations: executive roster and account management."""

from __future__ import annotations

from datetime import date, datetime, timedelta, timezone
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import delete, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.auth.password import hash_password
from app.models.entities import AttendanceLocationPoint, CheckIn, User, UserActivity
from app.repositories.executive_assignment_repository import ExecutiveAssignmentRepository
from app.repositories.user_repository import UserRepository
from app.schemas.user import (
    ActivityDaySummary,
    CreateUserRequest,
    ExecutiveResponse,
    ManagerTeamMemberResponse,
    ManagerTeamResponse,
    UpdateUserRequest,
    UserActivitySummaryResponse,
    UserTrackResponse,
)
from app.services.activity_tracking_service import ActivityTrackingService
from app.utils.enums import ActivityType, LocationPointSource, UserRole


class ManagerService:
    """Business logic for manager / super-admin web portal."""

    def __init__(self, db: Session) -> None:
        self.db = db
        self.user_repository = UserRepository(db)
        self.assignment_repository = ExecutiveAssignmentRepository(db)
        self.activity_tracking = ActivityTrackingService(db)

    def _get_default_admin_manager(self) -> User:
        admin_manager = self.user_repository.get_default_admin_manager()
        if not admin_manager:
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Default admin manager is not configured",
            )
        return admin_manager

    def _validate_manager_assignment(self, target_role: str, assigned_manager: User) -> None:
        if target_role == UserRole.MANAGER.value:
            if assigned_manager.role != UserRole.SUPER_ADMIN.value:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Managers must be assigned to the admin manager",
                )
            return

        if assigned_manager.role != UserRole.MANAGER.value:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Assigned manager not found",
            )

    def _is_executive_assigned_to_manager(self, executive_id: UUID, manager_id: UUID) -> bool:
        return self.assignment_repository.is_assigned(executive_id=executive_id, manager_id=manager_id)

    def _executive_manager_fields(self, user: User) -> dict:
        if user.role != UserRole.EXECUTIVE.value:
            manager_name = user.manager.full_name if user.manager else None
            return {
                "manager_id": user.manager_id,
                "manager_name": manager_name,
                "manager_ids": [user.manager_id] if user.manager_id else [],
                "manager_names": [manager_name] if manager_name else [],
            }

        managers = self.assignment_repository.list_managers_for_executive(user.id)
        manager_ids = [manager.id for manager in managers]
        manager_names = [manager.full_name for manager in managers]
        return {
            "manager_id": manager_ids[0] if manager_ids else None,
            "manager_name": ", ".join(manager_names) if manager_names else None,
            "manager_ids": manager_ids,
            "manager_names": manager_names,
        }

    def _to_executive_response(self, user: User) -> ExecutiveResponse:
        manager_fields = self._executive_manager_fields(user)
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
            is_active=user.is_active,
            last_login=user.last_login,
            last_logout=user.last_logout,
            checkin_time=checkin_time,
            checkout_time=checkout_time,
            is_checked_in=is_checked_in,
            created_at=user.created_at,
            **manager_fields,
        )

    def list_executives(self, actor: User) -> list[ExecutiveResponse]:
        if actor.role == UserRole.SUPER_ADMIN.value:
            users = self.user_repository.list_executives(
                include_managers=True,
                include_super_admins=False,
            )
        elif actor.role == UserRole.MANAGER.value:
            users = self.user_repository.list_executives(manager_id=actor.id)
        else:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")
        return [self._to_executive_response(user) for user in users]

    def create_user(self, actor: User, payload: CreateUserRequest) -> ExecutiveResponse:
        if actor.role == UserRole.MANAGER.value:
            if payload.role != UserRole.EXECUTIVE.value:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Managers can only create executive accounts",
                )
        elif actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Insufficient role",
            )

        if self.user_repository.get_by_email(payload.email):
            raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Email already exists")
        if self.user_repository.get_by_employee_id(payload.employee_id):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Employee ID already exists",
            )

        email = payload.email.strip().lower()
        employee_id = payload.employee_id.strip()
        deleted_user = self.user_repository.get_by_employee_id_including_deleted(employee_id)
        if deleted_user and deleted_user.is_deleted:
            email_owner = self.user_repository.get_by_email_including_deleted(email)
            if email_owner and email_owner.id != deleted_user.id:
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail="Email already exists",
                )
            return self._reactivate_deleted_user(actor, deleted_user, payload, email=email)

        manager_id: UUID | None = None
        initial_executive_manager_id: UUID | None = None
        if actor.role == UserRole.MANAGER.value:
            initial_executive_manager_id = actor.id
        elif payload.role == UserRole.MANAGER.value:
            if payload.manager_id is not None:
                assigned_manager = self.user_repository.get_active_by_id(payload.manager_id)
                if not assigned_manager:
                    raise HTTPException(
                        status_code=status.HTTP_400_BAD_REQUEST,
                        detail="Assigned admin manager not found",
                    )
                self._validate_manager_assignment(payload.role, assigned_manager)
                manager_id = assigned_manager.id
            else:
                manager_id = self._get_default_admin_manager().id
        elif payload.role == UserRole.EXECUTIVE.value and payload.manager_id is not None:
            assigned_manager = self.user_repository.get_active_by_id(payload.manager_id)
            if not assigned_manager:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Assigned manager not found",
                )
            self._validate_manager_assignment(payload.role, assigned_manager)
            initial_executive_manager_id = assigned_manager.id

        try:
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
            if initial_executive_manager_id is not None:
                self.assignment_repository.assign(
                    executive_id=user.id,
                    manager_id=initial_executive_manager_id,
                )
                self.db.commit()
        except IntegrityError as exc:
            self.db.rollback()
            raise self._conflict_from_integrity_error(exc) from exc

        user = self.user_repository.get_by_id_with_manager(user.id) or user
        return self._to_executive_response(user)

    def _conflict_from_integrity_error(self, exc: IntegrityError) -> HTTPException:
        message = str(getattr(exc, "orig", exc)).lower()
        if "employee_id" in message:
            detail = "Employee ID already exists"
        elif "email" in message:
            detail = "Email already exists"
        else:
            detail = "Account already exists"
        return HTTPException(status_code=status.HTTP_409_CONFLICT, detail=detail)

    def _reactivate_deleted_user(
        self,
        actor: User,
        deleted_user: User,
        payload: CreateUserRequest,
        *,
        email: str,
    ) -> ExecutiveResponse:
        manager_id: UUID | None = None
        initial_executive_manager_id: UUID | None = None
        if actor.role == UserRole.MANAGER.value:
            initial_executive_manager_id = actor.id
        elif payload.role == UserRole.MANAGER.value:
            manager_id = self._get_default_admin_manager().id
        elif payload.manager_id is not None:
            assigned_manager = self.user_repository.get_active_by_id(payload.manager_id)
            if not assigned_manager:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Assigned manager not found",
                )
            self._validate_manager_assignment(payload.role, assigned_manager)
            initial_executive_manager_id = assigned_manager.id

        self.user_repository.update(
            deleted_user,
            full_name=payload.full_name,
            email=email,
            phone=payload.phone,
            password_hash=hash_password(payload.password),
            role=payload.role,
            department=payload.department,
            designation=payload.designation,
            state=payload.state,
            work_location=payload.work_location,
            manager_id=manager_id,
            is_active=True,
            is_deleted=False,
            deleted_at=None,
            face_embedding_path=None,
            last_login=None,
            last_logout=None,
        )

        if payload.role == UserRole.EXECUTIVE.value:
            self.assignment_repository.clear_executive_assignments(deleted_user.id)
            if initial_executive_manager_id is not None:
                self.assignment_repository.assign(
                    executive_id=deleted_user.id,
                    manager_id=initial_executive_manager_id,
                )
                self.db.commit()

        refreshed = self.user_repository.get_by_id_with_manager(deleted_user.id) or deleted_user
        return self._to_executive_response(refreshed)

    def _ensure_can_manage_target(self, actor: User, target: User, *, allow_self: bool = False) -> None:
        if not allow_self and target.id == actor.id:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Cannot modify your own account here")

        if actor.role == UserRole.MANAGER.value:
            if target.role != UserRole.EXECUTIVE.value or not self._is_executive_assigned_to_manager(
                target.id, actor.id
            ):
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
        if actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only super admin can update accounts",
            )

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
        if "manager_id" in payload.model_fields_set and target.role == UserRole.MANAGER.value:
            if actor.role != UserRole.SUPER_ADMIN.value:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Only super admin can reassign reporting managers",
                )
            if payload.manager_id:
                assigned_manager = self.user_repository.get_active_by_id(payload.manager_id)
                if not assigned_manager:
                    raise HTTPException(
                        status_code=status.HTTP_400_BAD_REQUEST,
                        detail="Assigned manager not found",
                    )
                self._validate_manager_assignment(target.role, assigned_manager)
                updates["manager_id"] = assigned_manager.id
            else:
                updates["manager_id"] = self._get_default_admin_manager().id
        if "manager_id" in payload.model_fields_set and target.role == UserRole.EXECUTIVE.value:
            if actor.role != UserRole.SUPER_ADMIN.value:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Only super admin can reassign executives to managers",
                )
            if payload.manager_id:
                assigned_manager = self.user_repository.get_active_by_id(payload.manager_id)
                if not assigned_manager:
                    raise HTTPException(
                        status_code=status.HTTP_400_BAD_REQUEST,
                        detail="Assigned manager not found",
                    )
                self._validate_manager_assignment(target.role, assigned_manager)
                self.assignment_repository.assign(
                    executive_id=target.id,
                    manager_id=assigned_manager.id,
                )
            else:
                self.assignment_repository.clear_executive_assignments(target.id)
        if payload.is_active is not None:
            updates["is_active"] = payload.is_active
        if payload.password:
            updates["password_hash"] = hash_password(payload.password)

        if not updates and "manager_id" not in payload.model_fields_set:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="No changes provided")

        if updates:
            self.user_repository.update(target, **updates)
        elif "manager_id" in payload.model_fields_set and target.role == UserRole.EXECUTIVE.value:
            self.db.commit()
        refreshed = self.user_repository.get_by_id_with_manager(target.id) or target
        return self._to_executive_response(refreshed)

    def delete_user(self, actor: User, user_id: UUID) -> None:
        if actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only super admin can delete accounts",
            )

        target = self.user_repository.get_active_by_id(user_id)
        if not target:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
        if target.id == actor.id:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Cannot delete your own account")

        if target.role == UserRole.SUPER_ADMIN.value:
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
            if target.role != UserRole.EXECUTIVE.value or not self._is_executive_assigned_to_manager(
                target.id, actor.id
            ):
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Managers can only track their own executives",
                )
        elif actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only manager can view executive activity",
            )
        elif target.role != UserRole.EXECUTIVE.value:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Activity is available for executives only",
            )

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
            if target.role != UserRole.EXECUTIVE.value or not self._is_executive_assigned_to_manager(
                target.id, actor.id
            ):
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Managers can only track their own executives",
                )
        elif actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only manager can view executive activity",
            )
        elif target.role != UserRole.EXECUTIVE.value:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Activity is available for executives only",
            )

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
            if target.role != UserRole.EXECUTIVE.value or not self._is_executive_assigned_to_manager(
                target.id, actor.id
            ):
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

    def _assert_can_reset_daily_session(self, actor: User, user_id: UUID, *, on_date: date) -> User:
        today = datetime.now(timezone.utc).date()
        if on_date != today:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Only today's login/logout can be reset",
            )

        target = self.user_repository.get_by_id_with_manager(user_id)
        if not target or target.is_deleted:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

        if target.role != UserRole.EXECUTIVE.value:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Login/logout reset is only available for executives",
            )

        if actor.role == UserRole.MANAGER.value:
            if not self._is_executive_assigned_to_manager(target.id, actor.id):
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Managers can only reset sessions for their own executives",
                )
        elif actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")

        return target

    @staticmethod
    def _day_bounds(on_date: date) -> tuple[datetime, datetime]:
        day_start = datetime.combine(on_date, datetime.min.time(), tzinfo=timezone.utc)
        return day_start, day_start + timedelta(days=1)

    def clear_daily_login(self, actor: User, user_id: UUID, *, on_date: date) -> ExecutiveResponse:
        """Remove today's mistaken field check-in (Start Work) so the executive can begin again."""
        target = self._assert_can_reset_daily_session(actor, user_id, on_date=on_date)
        day_start, day_end = self._day_bounds(on_date)

        checkins = list(
            self.db.scalars(
                select(CheckIn).where(
                    CheckIn.executive_id == target.id,
                    CheckIn.checkin_time >= day_start,
                    CheckIn.checkin_time < day_end,
                )
            ).all()
        )
        if not checkins:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="No login recorded for today",
            )

        checkin_ids = [checkin.id for checkin in checkins]
        self.db.execute(
            delete(AttendanceLocationPoint).where(AttendanceLocationPoint.checkin_id.in_(checkin_ids))
        )
        for checkin in checkins:
            self.db.delete(checkin)

        login_types = {
            ActivityType.LOGIN.value,
            ActivityType.CHECK_IN.value,
            ActivityType.LOCATION.value,
        }
        self.db.execute(
            delete(UserActivity).where(
                UserActivity.user_id == target.id,
                UserActivity.occurred_at >= day_start,
                UserActivity.occurred_at < day_end,
                UserActivity.activity_type.in_(login_types),
            )
        )

        if target.last_login and day_start <= target.last_login < day_end:
            target.last_login = None

        self.db.add(target)
        self.db.commit()
        refreshed = self.user_repository.get_by_id_with_manager(target.id) or target
        return self._to_executive_response(refreshed)

    def clear_daily_logout(self, actor: User, user_id: UUID, *, on_date: date) -> ExecutiveResponse:
        """Remove today's mistaken field check-out (End Work) while keeping the check-in."""
        target = self._assert_can_reset_daily_session(actor, user_id, on_date=on_date)
        day_start, day_end = self._day_bounds(on_date)

        checkin = self.db.scalar(
            select(CheckIn).where(
                CheckIn.executive_id == target.id,
                CheckIn.checkin_time >= day_start,
                CheckIn.checkin_time < day_end,
            )
        )
        if not checkin:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="No login recorded for today",
            )
        if checkin.checkout_time is None:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="No logout recorded for today",
            )

        self.db.execute(
            delete(AttendanceLocationPoint).where(
                AttendanceLocationPoint.checkin_id == checkin.id,
                AttendanceLocationPoint.source == LocationPointSource.CHECK_OUT.value,
            )
        )

        checkin.checkout_time = None
        checkin.checkout_place = None
        checkin.checkout_latitude = None
        checkin.checkout_longitude = None
        checkin.checkout_selfie_path = None
        self.db.add(checkin)

        logout_types = {ActivityType.LOGOUT.value, ActivityType.CHECK_OUT.value}
        self.db.execute(
            delete(UserActivity).where(
                UserActivity.user_id == target.id,
                UserActivity.occurred_at >= day_start,
                UserActivity.occurred_at < day_end,
                UserActivity.activity_type.in_(logout_types),
            )
        )

        if target.last_logout and day_start <= target.last_logout < day_end:
            target.last_logout = None

        self.db.add(target)
        self.db.commit()
        refreshed = self.user_repository.get_by_id_with_manager(target.id) or target
        return self._to_executive_response(refreshed)

    def clear_daily_session(self, actor: User, user_id: UUID, *, on_date: date) -> ExecutiveResponse:
        """Reset both today's login and logout (legacy combined action)."""
        target = self._assert_can_reset_daily_session(actor, user_id, on_date=on_date)
        day_start, day_end = self._day_bounds(on_date)
        session_types = {
            ActivityType.LOGIN.value,
            ActivityType.LOGOUT.value,
            ActivityType.CHECK_IN.value,
            ActivityType.CHECK_OUT.value,
            ActivityType.LOCATION.value,
        }

        checkins = list(
            self.db.scalars(
                select(CheckIn).where(
                    CheckIn.executive_id == target.id,
                    CheckIn.checkin_time >= day_start,
                    CheckIn.checkin_time < day_end,
                )
            ).all()
        )
        checkin_ids = [checkin.id for checkin in checkins]
        if checkin_ids:
            self.db.execute(
                delete(AttendanceLocationPoint).where(AttendanceLocationPoint.checkin_id.in_(checkin_ids))
            )
            for checkin in checkins:
                self.db.delete(checkin)

        self.db.execute(
            delete(UserActivity).where(
                UserActivity.user_id == target.id,
                UserActivity.occurred_at >= day_start,
                UserActivity.occurred_at < day_end,
                UserActivity.activity_type.in_(session_types),
            )
        )

        if target.last_login and day_start <= target.last_login < day_end:
            target.last_login = None
        if target.last_logout and day_start <= target.last_logout < day_end:
            target.last_logout = None

        self.db.add(target)
        self.db.commit()

        refreshed = self.user_repository.get_by_id_with_manager(target.id) or target
        return self._to_executive_response(refreshed)

    def get_manager_team(self, actor: User, manager_id: UUID) -> ManagerTeamResponse:
        if actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only super admin can manage manager teams",
            )

        manager = self.user_repository.get_active_by_id(manager_id)
        if not manager or manager.role != UserRole.MANAGER.value:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Manager not found")

        assigned_ids = set(self.assignment_repository.list_executive_ids_for_manager(manager_id))
        executives = self.user_repository.list_executives()
        members: list[ManagerTeamMemberResponse] = []
        for executive in executives:
            if executive.role != UserRole.EXECUTIVE.value:
                continue
            response = self._to_executive_response(executive)
            members.append(ManagerTeamMemberResponse(**response.model_dump(), is_assigned=executive.id in assigned_ids))

        return ManagerTeamResponse(manager=self._to_executive_response(manager), executives=members)

    def assign_executive_to_manager(self, actor: User, manager_id: UUID, executive_id: UUID) -> ManagerTeamResponse:
        if actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only super admin can assign executives",
            )

        manager = self.user_repository.get_active_by_id(manager_id)
        if not manager or manager.role != UserRole.MANAGER.value:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Manager not found")

        executive = self.user_repository.get_active_by_id(executive_id)
        if not executive or executive.role != UserRole.EXECUTIVE.value:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Executive not found")

        self.assignment_repository.assign(executive_id=executive.id, manager_id=manager.id)
        self.db.commit()
        return self.get_manager_team(actor, manager_id)

    def unassign_executive_from_manager(
        self, actor: User, manager_id: UUID, executive_id: UUID
    ) -> ManagerTeamResponse:
        if actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only super admin can unassign executives",
            )

        manager = self.user_repository.get_active_by_id(manager_id)
        if not manager or manager.role != UserRole.MANAGER.value:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Manager not found")

        executive = self.user_repository.get_active_by_id(executive_id)
        if not executive or executive.role != UserRole.EXECUTIVE.value:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Executive not found")

        self.assignment_repository.unassign(executive_id=executive.id, manager_id=manager.id)
        self.db.commit()
        return self.get_manager_team(actor, manager_id)

    def bulk_assign_executives_to_manager(
        self,
        actor: User,
        manager_id: UUID,
        executive_ids: list[UUID],
        *,
        assign: bool,
    ) -> ManagerTeamResponse:
        if actor.role != UserRole.SUPER_ADMIN.value:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only super admin can assign executives",
            )

        manager = self.user_repository.get_active_by_id(manager_id)
        if not manager or manager.role != UserRole.MANAGER.value:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Manager not found")

        unique_ids = list(dict.fromkeys(executive_ids))
        for executive_id in unique_ids:
            executive = self.user_repository.get_active_by_id(executive_id)
            if not executive or executive.role != UserRole.EXECUTIVE.value:
                raise HTTPException(
                    status_code=status.HTTP_404_NOT_FOUND,
                    detail=f"Executive not found: {executive_id}",
                )
            if assign:
                self.assignment_repository.assign(
                    executive_id=executive.id,
                    manager_id=manager.id,
                )
            else:
                self.assignment_repository.unassign(
                    executive_id=executive.id,
                    manager_id=manager.id,
                )

        self.db.commit()
        return self.get_manager_team(actor, manager_id)
