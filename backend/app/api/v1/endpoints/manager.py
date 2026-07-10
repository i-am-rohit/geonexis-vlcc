"""Manager portal endpoints for web app."""

from __future__ import annotations

from datetime import date
from uuid import UUID

from fastapi import APIRouter, Depends, Query

from app.auth.dependencies import RequireManagerOrSuperAdmin
from app.core.dependencies import get_manager_service
from app.models.entities import User
from app.schemas.base import CommonResponse, MessageResponse
from app.schemas.user import (
    CreateUserRequest,
    ExecutiveResponse,
    UpdateUserRequest,
    UserActivitySummaryResponse,
    UserTrackResponse,
)
from app.services.manager_service import ManagerService

router = APIRouter(prefix="/manager", tags=["Manager"])


@router.get("/executives", response_model=CommonResponse[list[ExecutiveResponse]])
async def list_executives(
    actor: User = Depends(RequireManagerOrSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[list[ExecutiveResponse]]:
    executives = manager_service.list_executives(actor)
    return CommonResponse(message="Executives loaded", data=executives)


@router.get("/users/{user_id}/track", response_model=CommonResponse[UserTrackResponse])
async def get_user_track(
    user_id: UUID,
    on_date: date | None = Query(
        default=None,
        description="Filter track activity by calendar date (YYYY-MM-DD). Defaults to today (UTC).",
    ),
    actor: User = Depends(RequireManagerOrSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[UserTrackResponse]:
    track = manager_service.get_user_track(actor, user_id, on_date=on_date)
    return CommonResponse(message="User activity loaded", data=track)


@router.get("/users/{user_id}/activity-summary", response_model=CommonResponse[UserActivitySummaryResponse])
async def get_user_activity_summary(
    user_id: UUID,
    days: int | None = Query(
        default=None,
        ge=1,
        le=90,
        description="Rolling window ending today (used when from_date/to_date omitted)",
    ),
    from_date: date | None = Query(
        default=None,
        description="Range start (YYYY-MM-DD). Defaults to first day of current month.",
    ),
    to_date: date | None = Query(
        default=None,
        description="Range end (YYYY-MM-DD). Defaults to today (UTC).",
    ),
    actor: User = Depends(RequireManagerOrSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[UserActivitySummaryResponse]:
    summary = manager_service.get_user_activity_summary(
        actor,
        user_id,
        days=days,
        from_date=from_date,
        to_date=to_date,
    )
    return CommonResponse(message="Activity summary loaded", data=summary)


@router.post("/users/{user_id}/close-checkin", response_model=CommonResponse[ExecutiveResponse])
async def close_checkin(
    user_id: UUID,
    actor: User = Depends(RequireManagerOrSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[ExecutiveResponse]:
    user = manager_service.close_checkin(actor, user_id)
    return CommonResponse(message="Check-in closed", data=user)


@router.post("/users", response_model=CommonResponse[ExecutiveResponse], status_code=201)
async def create_user(
    payload: CreateUserRequest,
    actor: User = Depends(RequireManagerOrSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[ExecutiveResponse]:
    user = manager_service.create_user(actor, payload)
    return CommonResponse(message="User created", data=user)


@router.patch("/users/{user_id}", response_model=CommonResponse[ExecutiveResponse])
async def update_user(
    user_id: UUID,
    payload: UpdateUserRequest,
    actor: User = Depends(RequireManagerOrSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[ExecutiveResponse]:
    user = manager_service.update_user(actor, user_id, payload)
    return CommonResponse(message="User updated", data=user)


@router.delete("/users/{user_id}", response_model=MessageResponse)
async def delete_user(
    user_id: UUID,
    actor: User = Depends(RequireManagerOrSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> MessageResponse:
    manager_service.delete_user(actor, user_id)
    return MessageResponse(message="User deleted")
