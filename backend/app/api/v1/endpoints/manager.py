"""Manager portal endpoints for web app."""

from __future__ import annotations

from datetime import date
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.auth.dependencies import RequireManagerOrSuperAdmin, RequireSuperAdmin
from app.core.dependencies import get_ai_service, get_manager_service, get_meeting_service
from app.models.entities import User
from app.schemas.base import CommonResponse, MessageResponse
from app.schemas.user import (
    CreateUserRequest,
    ExecutiveResponse,
    ManagerTeamBulkAssignRequest,
    ManagerTeamResponse,
    UpdateUserRequest,
    UserActivitySummaryResponse,
    UserTrackResponse,
)
from app.schemas.meeting import MeetingInsightsResponse, MeetingListResponse, TranscriptResponse
from app.services.ai_service import AIService
from app.services.manager_service import ManagerService
from app.services.meeting_service import MeetingService

router = APIRouter(prefix="/manager", tags=["Manager"])


@router.get("/executives", response_model=CommonResponse[list[ExecutiveResponse]])
async def list_executives(
    actor: User = Depends(RequireManagerOrSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[list[ExecutiveResponse]]:
    executives = manager_service.list_executives(actor)
    return CommonResponse(message="Executives loaded", data=executives)


@router.get("/managers/{manager_id}/team", response_model=CommonResponse[ManagerTeamResponse])
async def get_manager_team(
    manager_id: UUID,
    actor: User = Depends(RequireSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[ManagerTeamResponse]:
    team = manager_service.get_manager_team(actor, manager_id)
    return CommonResponse(message="Manager team loaded", data=team)


@router.post(
    "/managers/{manager_id}/executives/{executive_id}",
    response_model=CommonResponse[ManagerTeamResponse],
)
async def assign_executive_to_manager(
    manager_id: UUID,
    executive_id: UUID,
    actor: User = Depends(RequireSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[ManagerTeamResponse]:
    team = manager_service.assign_executive_to_manager(actor, manager_id, executive_id)
    return CommonResponse(message="Executive assigned", data=team)


@router.delete(
    "/managers/{manager_id}/executives/{executive_id}",
    response_model=CommonResponse[ManagerTeamResponse],
)
async def unassign_executive_from_manager(
    manager_id: UUID,
    executive_id: UUID,
    actor: User = Depends(RequireSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[ManagerTeamResponse]:
    team = manager_service.unassign_executive_from_manager(actor, manager_id, executive_id)
    return CommonResponse(message="Executive unassigned", data=team)


@router.post(
    "/managers/{manager_id}/executives/bulk",
    response_model=CommonResponse[ManagerTeamResponse],
)
async def bulk_assign_executives_to_manager(
    manager_id: UUID,
    payload: ManagerTeamBulkAssignRequest,
    actor: User = Depends(RequireSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[ManagerTeamResponse]:
    team = manager_service.bulk_assign_executives_to_manager(
        actor,
        manager_id,
        payload.executive_ids,
        assign=payload.assign,
    )
    action = "assigned" if payload.assign else "unassigned"
    return CommonResponse(message=f"Executives {action}", data=team)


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


@router.get("/users/{user_id}/meetings", response_model=CommonResponse[MeetingListResponse])
async def list_executive_meetings(
    user_id: UUID,
    on_date: date | None = Query(default=None, description="Filter by meeting date (YYYY-MM-DD)"),
    actor: User = Depends(RequireManagerOrSuperAdmin),
    meeting_service: MeetingService = Depends(get_meeting_service),
) -> CommonResponse[MeetingListResponse]:
    meetings = meeting_service.list_executive_meetings(actor, user_id, on_date=on_date)
    return CommonResponse(message="Meetings loaded", data=meetings)


@router.get("/meetings/{meeting_id}/transcript", response_model=CommonResponse[TranscriptResponse])
async def get_meeting_transcript(
    meeting_id: UUID,
    actor: User = Depends(RequireManagerOrSuperAdmin),
    meeting_service: MeetingService = Depends(get_meeting_service),
) -> CommonResponse[TranscriptResponse]:
    transcript = meeting_service.get_transcript_for_manager(actor, meeting_id)
    return CommonResponse(message="Transcript loaded", data=transcript)


@router.delete("/meetings/{meeting_id}", response_model=MessageResponse)
async def delete_meeting(
    meeting_id: UUID,
    actor: User = Depends(RequireManagerOrSuperAdmin),
    meeting_service: MeetingService = Depends(get_meeting_service),
) -> MessageResponse:
    meeting_service.delete_meeting_for_manager(actor, meeting_id)
    return MessageResponse(message="Meeting transcript deleted")


@router.get("/meetings/{meeting_id}/insights", response_model=CommonResponse[MeetingInsightsResponse])
async def get_meeting_insights(
    meeting_id: UUID,
    actor: User = Depends(RequireManagerOrSuperAdmin),
    meeting_service: MeetingService = Depends(get_meeting_service),
    ai_service: AIService = Depends(get_ai_service),
) -> CommonResponse[MeetingInsightsResponse]:
    try:
        insights = meeting_service.get_insights_for_manager(actor, meeting_id)
    except HTTPException as exc:
        if exc.status_code != status.HTTP_404_NOT_FOUND:
            raise
        insights = await meeting_service.generate_insights_for_manager(actor, meeting_id, ai_service)
    else:
        insights.open_web_ui_url = ai_service.open_web_ui_url()
    return CommonResponse(message="Insights loaded", data=insights)


@router.post("/meetings/{meeting_id}/insights", response_model=CommonResponse[MeetingInsightsResponse])
async def generate_meeting_insights(
    meeting_id: UUID,
    refresh: bool = Query(default=False, description="Regenerate even if cached insights exist"),
    actor: User = Depends(RequireManagerOrSuperAdmin),
    meeting_service: MeetingService = Depends(get_meeting_service),
    ai_service: AIService = Depends(get_ai_service),
) -> CommonResponse[MeetingInsightsResponse]:
    insights = await meeting_service.generate_insights_for_manager(
        actor,
        meeting_id,
        ai_service,
        refresh=refresh,
    )
    message = "Insights regenerated" if refresh else ("Insights loaded" if insights.cached else "Insights generated")
    return CommonResponse(message=message, data=insights)


@router.post("/users/{user_id}/close-checkin", response_model=CommonResponse[ExecutiveResponse])
async def close_checkin(
    user_id: UUID,
    actor: User = Depends(RequireManagerOrSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[ExecutiveResponse]:
    user = manager_service.close_checkin(actor, user_id)
    return CommonResponse(message="Check-in closed", data=user)


@router.post("/users/{user_id}/clear-daily-login", response_model=CommonResponse[ExecutiveResponse])
async def clear_daily_login(
    user_id: UUID,
    on_date: date = Query(description="Calendar date to reset (must be today)"),
    actor: User = Depends(RequireManagerOrSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[ExecutiveResponse]:
    user = manager_service.clear_daily_login(actor, user_id, on_date=on_date)
    return CommonResponse(message="Today's login reset", data=user)


@router.post("/users/{user_id}/clear-daily-logout", response_model=CommonResponse[ExecutiveResponse])
async def clear_daily_logout(
    user_id: UUID,
    on_date: date = Query(description="Calendar date to reset (must be today)"),
    actor: User = Depends(RequireManagerOrSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[ExecutiveResponse]:
    user = manager_service.clear_daily_logout(actor, user_id, on_date=on_date)
    return CommonResponse(message="Today's logout reset", data=user)


@router.post("/users/{user_id}/clear-daily-session", response_model=CommonResponse[ExecutiveResponse])
async def clear_daily_session(
    user_id: UUID,
    on_date: date = Query(description="Calendar date to reset (must be today)"),
    actor: User = Depends(RequireManagerOrSuperAdmin),
    manager_service: ManagerService = Depends(get_manager_service),
) -> CommonResponse[ExecutiveResponse]:
    user = manager_service.clear_daily_session(actor, user_id, on_date=on_date)
    return CommonResponse(message="Today's login/logout reset", data=user)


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
