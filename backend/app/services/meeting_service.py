"""Meeting lifecycle and transcript persistence."""

from __future__ import annotations

from datetime import date, datetime, time, timezone
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session, joinedload

from app.models.entities import Customer, Meeting, Summary, Transcript, User, UserActivity
from app.repositories.customer_repository import CustomerRepository
from app.repositories.meeting_repository import MeetingRepository
from app.repositories.transcript_repository import TranscriptRepository
from app.repositories.user_repository import UserRepository
from app.schemas.customer import CreateCustomerRequest, CustomerResponse
from app.schemas.meeting import (
    CompleteMeetingRequest,
    MeetingInsightsResponse,
    MeetingListResponse,
    MeetingResponse,
    StartMeetingRequest,
    TranscriptResponse,
)
from app.services.activity_tracking_service import ActivityTrackingService
from app.services.ai_service import AIService
from app.services.manager_service import ManagerService
from app.utils.enums import ActivityType, MeetingStatus, UserRole
from app.utils.logger import get_logger

logger = get_logger(__name__)

DEFAULT_MEETING_CUSTOMER_NAME = "Field Meeting"
DEFAULT_MEETING_CUSTOMER_CODE_PREFIX = "WALKIN"


class MeetingService:
    def __init__(self, db: Session) -> None:
        self.db = db
        self.meetings = MeetingRepository(db)
        self.customers = CustomerRepository(db)
        self.transcripts = TranscriptRepository(db)
        self.users = UserRepository(db)
        self.manager_service = ManagerService(db)
        self.activity_tracking = ActivityTrackingService(db)

    def _customer_to_response(self, customer: Customer) -> CustomerResponse:
        return CustomerResponse(
            id=customer.id,
            customer_code=customer.customer_code,
            name=customer.name,
            phone=customer.phone,
            email=customer.email,
            address=customer.address,
            city=customer.city,
            state=customer.state,
        )

    def _generate_customer_code(self) -> str:
        from uuid import uuid4

        for _ in range(5):
            code = f"CUST{uuid4().hex[:8].upper()}"
            if not self.customers.get_by_code(code):
                return code
        return f"CUST{uuid4().hex[:12].upper()}"

    def _assert_executive(self, user: User) -> None:
        if user.role != UserRole.EXECUTIVE.value:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Only executives can use meetings")

    def _to_response(self, meeting: Meeting) -> MeetingResponse:
        transcript = meeting.transcript
        duration_seconds = None
        if meeting.start_time and meeting.end_time:
            start_dt = datetime.combine(meeting.meeting_date, meeting.start_time, tzinfo=timezone.utc)
            end_dt = datetime.combine(meeting.meeting_date, meeting.end_time, tzinfo=timezone.utc)
            duration_seconds = max(int((end_dt - start_dt).total_seconds()), 0)

        return MeetingResponse(
            id=meeting.id,
            executive_id=meeting.executive_id,
            customer_id=meeting.customer_id,
            customer_name=meeting.customer.name if meeting.customer else None,
            executive_name=meeting.executive.full_name if meeting.executive else None,
            meeting_date=meeting.meeting_date,
            start_time=meeting.start_time,
            end_time=meeting.end_time,
            status=meeting.status,
            language=meeting.language,
            gps_latitude=float(meeting.gps_latitude) if meeting.gps_latitude is not None else None,
            gps_longitude=float(meeting.gps_longitude) if meeting.gps_longitude is not None else None,
            duration_seconds=duration_seconds,
            transcript=(
                TranscriptResponse(
                    id=transcript.id,
                    meeting_id=transcript.meeting_id,
                    transcript_text=transcript.transcript_text,
                    language=transcript.language,
                    created_at=transcript.created_at,
                )
                if transcript
                else None
            ),
        )

    def _load_meeting(self, meeting_id: UUID) -> Meeting:
        stmt = (
            select(Meeting)
            .options(
                joinedload(Meeting.customer),
                joinedload(Meeting.executive),
                joinedload(Meeting.transcript),
                joinedload(Meeting.summary),
            )
            .where(Meeting.id == meeting_id)
        )
        meeting = self.db.scalar(stmt)
        if not meeting:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Meeting not found")
        return meeting

    def list_assigned_customers(self, user: User) -> list[Customer]:
        self._assert_executive(user)
        return self.customers.list_by_executive(user.id)

    def create_customer(self, user: User, payload: CreateCustomerRequest) -> CustomerResponse:
        self._assert_executive(user)
        name = payload.name.strip()
        if not name:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Customer name is required")

        customer = Customer(
            customer_code=self._generate_customer_code(),
            name=name,
            phone=payload.phone.strip() if payload.phone and payload.phone.strip() else None,
            email=payload.email.strip().lower() if payload.email and payload.email.strip() else None,
            address=payload.address.strip() if payload.address and payload.address.strip() else None,
            city=payload.city.strip() if payload.city and payload.city.strip() else None,
            state=payload.state.strip() if payload.state and payload.state.strip() else None,
            assigned_executive_id=user.id,
        )
        self.db.add(customer)
        self.db.commit()
        self.db.refresh(customer)
        return self._customer_to_response(customer)

    def _default_meeting_customer(self, user: User) -> Customer:
        code = f"{DEFAULT_MEETING_CUSTOMER_CODE_PREFIX}{str(user.id).replace('-', '')[:8].upper()}"
        existing = self.customers.get_by_code(code)
        if existing:
            return existing

        customer = Customer(
            customer_code=code,
            name=DEFAULT_MEETING_CUSTOMER_NAME,
            assigned_executive_id=user.id,
        )
        self.db.add(customer)
        self.db.flush()
        return customer

    def _abandon_stale_in_progress_meetings(self, user: User) -> None:
        """Close orphaned in-progress meetings so a new session can start cleanly."""
        stmt = select(Meeting).where(
            Meeting.executive_id == user.id,
            Meeting.status == MeetingStatus.IN_PROGRESS.value,
        )
        rows = list(self.db.scalars(stmt).all())
        if not rows:
            return

        now = datetime.now(timezone.utc)
        for meeting in rows:
            meeting.end_time = now.time().replace(microsecond=0)
            meeting.status = MeetingStatus.COMPLETED.value
            if not meeting.transcript:
                started = meeting.start_time.isoformat() if meeting.start_time else "unknown"
                self.db.add(
                    Transcript(
                        meeting_id=meeting.id,
                        transcript_text=f"[Meeting auto-closed — started {started} UTC, no transcript submitted]",
                        language=None,
                    )
                )
        self.db.flush()

    def start_meeting(self, user: User, payload: StartMeetingRequest) -> MeetingResponse:
        self._assert_executive(user)
        self._abandon_stale_in_progress_meetings(user)
        if payload.customer_id is None:
            customer = self._default_meeting_customer(user)
        else:
            customer = self.customers.get_by_id(payload.customer_id)
            if not customer or customer.is_deleted:
                raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Customer not found")
            if customer.assigned_executive_id != user.id:
                raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Customer not assigned to you")

        now = datetime.now(timezone.utc)
        meeting = Meeting(
            executive_id=user.id,
            customer_id=customer.id,
            meeting_date=now.date(),
            start_time=now.time().replace(microsecond=0),
            status=MeetingStatus.IN_PROGRESS.value,
            gps_latitude=payload.latitude,
            gps_longitude=payload.longitude,
        )
        self.db.add(meeting)
        self.db.commit()
        self.db.refresh(meeting)
        meeting.customer = customer
        meeting.executive = user
        return self._to_response(meeting)

    def assert_active_meeting_for_transcription(self, user: User, meeting_id: UUID) -> Meeting:
        self._assert_executive(user)
        meeting = self._load_meeting(meeting_id)
        if meeting.executive_id != user.id:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not your meeting")
        if meeting.status != MeetingStatus.IN_PROGRESS.value:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Meeting is not in progress")
        return meeting

    def complete_meeting(self, user: User, meeting_id: UUID, payload: CompleteMeetingRequest) -> MeetingResponse:
        self._assert_executive(user)
        meeting = self._load_meeting(meeting_id)
        if meeting.executive_id != user.id:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not your meeting")
        if meeting.status == MeetingStatus.COMPLETED.value:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Meeting already completed")

        now = datetime.now(timezone.utc)
        meeting.end_time = now.time().replace(microsecond=0)
        meeting.status = MeetingStatus.COMPLETED.value
        meeting.language = payload.language or meeting.language

        transcript_text = payload.transcript_text.strip()
        started_label = meeting.start_time.isoformat() if meeting.start_time else "unknown"
        ended_label = meeting.end_time.isoformat() if meeting.end_time else now.time().replace(microsecond=0).isoformat()
        header = f"Meeting start: {meeting.meeting_date.isoformat()} {started_label} UTC\nMeeting end: {meeting.meeting_date.isoformat()} {ended_label} UTC"
        if not transcript_text:
            transcript_text = "[No speech captured — meeting timestamps recorded]"
        transcript_text = f"{header}\n\n{transcript_text}"

        if meeting.transcript:
            meeting.transcript.transcript_text = transcript_text
            meeting.transcript.language = payload.language
        else:
            transcript = Transcript(
                meeting_id=meeting.id,
                transcript_text=transcript_text,
                language=payload.language,
            )
            self.db.add(transcript)
            meeting.transcript = transcript

        self.db.add(meeting)
        self.db.commit()

        executive = self.users.get_by_id(user.id) or user
        customer_name = meeting.customer.name if meeting.customer else "Meeting"
        self.activity_tracking.record_activity(
            executive,
            ActivityType.MEETING,
            place_name=f"Meeting transcript: {customer_name}",
            occurred_at=now,
        )
        self.db.commit()

        return self._to_response(self._load_meeting(meeting.id))

    async def auto_generate_insights_on_complete(self, meeting_id: UUID, ai_service: AIService) -> None:
        """Best-effort AI summary for managers after an executive ends a meeting."""
        meeting = self._load_meeting(meeting_id)
        if not meeting.transcript or meeting.summary:
            return

        try:
            generated = await ai_service.generate_transcript_insights(
                meeting.transcript.transcript_text,
                language=meeting.transcript.language,
            )
        except Exception as exc:
            logger.warning("meeting.auto_insights_failed", meeting_id=str(meeting_id), error=str(exc))
            return

        key_insights = generated.get("key_insights") or []
        follow_up = generated.get("follow_up")
        if key_insights:
            insight_block = "KEY_INSIGHTS:\n" + "\n".join(f"- {item}" for item in key_insights)
            follow_up = f"{follow_up}\n\n{insight_block}".strip() if follow_up else insight_block

        action_items_payload = [{"text": item} for item in generated.get("action_items") or []]
        summary_row = Summary(
            meeting_id=meeting.id,
            summary=generated.get("summary") or "Meeting completed.",
            mom=generated.get("mom"),
            action_items=action_items_payload or None,
            sentiment=generated.get("sentiment"),
            follow_up=follow_up,
        )
        self.db.add(summary_row)
        self.db.commit()

    def list_my_meetings(self, user: User, *, limit: int = 20) -> MeetingListResponse:
        self._assert_executive(user)
        stmt = (
            select(Meeting)
            .options(
                joinedload(Meeting.customer),
                joinedload(Meeting.executive),
                joinedload(Meeting.transcript),
                joinedload(Meeting.summary),
            )
            .where(Meeting.executive_id == user.id)
            .order_by(Meeting.meeting_date.desc(), Meeting.created_at.desc())
            .limit(limit)
        )
        rows = list(self.db.scalars(stmt).unique().all())
        return MeetingListResponse(meetings=[self._to_response(row) for row in rows])

    def list_executive_meetings(
        self,
        actor: User,
        executive_id: UUID,
        *,
        on_date: date | None = None,
    ) -> MeetingListResponse:
        if actor.role not in {UserRole.MANAGER.value, UserRole.SUPER_ADMIN.value}:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")
        target = self.users.get_by_id(executive_id)
        if not target or target.is_deleted:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Executive not found")
        if actor.role == UserRole.MANAGER.value and not self.manager_service._is_executive_assigned_to_manager(
            target.id, actor.id
        ):
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Executive not in your team")

        stmt = (
            select(Meeting)
            .options(
                joinedload(Meeting.customer),
                joinedload(Meeting.executive),
                joinedload(Meeting.transcript),
                joinedload(Meeting.summary),
            )
            .where(Meeting.executive_id == executive_id)
        )
        if on_date is not None:
            stmt = stmt.where(Meeting.meeting_date == on_date)
        stmt = stmt.order_by(Meeting.start_time.desc().nullslast())
        rows = list(self.db.scalars(stmt).unique().all())
        return MeetingListResponse(meetings=[self._to_response(row) for row in rows])

    def get_transcript_for_manager(self, actor: User, meeting_id: UUID) -> TranscriptResponse:
        meeting = self._load_meeting(meeting_id)
        if actor.role not in {UserRole.MANAGER.value, UserRole.SUPER_ADMIN.value}:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")
        if actor.role == UserRole.MANAGER.value and not self.manager_service._is_executive_assigned_to_manager(
            meeting.executive_id, actor.id
        ):
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Executive not in your team")
        if not meeting.transcript:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Transcript not found")
        transcript = meeting.transcript
        return TranscriptResponse(
            id=transcript.id,
            meeting_id=transcript.meeting_id,
            transcript_text=transcript.transcript_text,
            language=transcript.language,
            created_at=transcript.created_at,
        )

    def delete_meeting_for_manager(self, actor: User, meeting_id: UUID) -> None:
        """Remove a meeting, its transcript/insights, and matching manager activity."""
        meeting = self._load_meeting(meeting_id)
        self._assert_manager_can_view_meeting(actor, meeting)

        executive_id = meeting.executive_id
        meeting_date = meeting.meeting_date
        customer_name = meeting.customer.name if meeting.customer else None

        if meeting.summary:
            self.db.delete(meeting.summary)
        if meeting.transcript:
            self.db.delete(meeting.transcript)

        # Best-effort clean of timeline entry created on complete.
        if meeting_date is not None:
            day_start = datetime.combine(meeting_date, time.min, tzinfo=timezone.utc)
            day_end = datetime.combine(meeting_date, time.max, tzinfo=timezone.utc)
            activities = list(
                self.db.scalars(
                    select(UserActivity).where(
                        UserActivity.user_id == executive_id,
                        UserActivity.activity_type == ActivityType.MEETING.value,
                        UserActivity.occurred_at >= day_start,
                        UserActivity.occurred_at <= day_end,
                    )
                ).all()
            )
            for activity in activities:
                if customer_name and activity.place_name and customer_name in activity.place_name:
                    self.db.delete(activity)
                elif not customer_name:
                    self.db.delete(activity)

        self.db.delete(meeting)
        self.db.commit()
        logger.info("meeting.deleted_by_manager", meeting_id=str(meeting_id), actor_id=str(actor.id))

    def _assert_manager_can_view_meeting(self, actor: User, meeting: Meeting) -> None:
        if actor.role not in {UserRole.MANAGER.value, UserRole.SUPER_ADMIN.value}:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")
        if actor.role == UserRole.MANAGER.value and not self.manager_service._is_executive_assigned_to_manager(
            meeting.executive_id, actor.id
        ):
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Executive not in your team")

    def _summary_to_insights(self, meeting_id: UUID, summary: Summary, *, cached: bool) -> MeetingInsightsResponse:
        action_items: list[str] = []
        if summary.action_items:
            for item in summary.action_items:
                if isinstance(item, str):
                    action_items.append(item)
                elif isinstance(item, dict):
                    text = item.get("text") or item.get("item") or item.get("title")
                    if text:
                        action_items.append(str(text))

        key_insights: list[str] = []
        follow_up = summary.follow_up
        if follow_up and "KEY_INSIGHTS:" in follow_up:
            parts = follow_up.split("KEY_INSIGHTS:", 1)
            follow_up = parts[0].strip() or None
            key_insights = [line.strip("- ").strip() for line in parts[1].splitlines() if line.strip()]

        return MeetingInsightsResponse(
            meeting_id=meeting_id,
            summary=summary.summary,
            mom=summary.mom,
            action_items=action_items,
            sentiment=summary.sentiment,
            follow_up=follow_up,
            key_insights=key_insights,
            cached=cached,
            created_at=summary.created_at,
        )

    def get_insights_for_manager(self, actor: User, meeting_id: UUID) -> MeetingInsightsResponse:
        meeting = self._load_meeting(meeting_id)
        self._assert_manager_can_view_meeting(actor, meeting)
        if not meeting.summary:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Insights not generated yet")
        return self._summary_to_insights(meeting_id, meeting.summary, cached=True)

    async def generate_insights_for_manager(
        self,
        actor: User,
        meeting_id: UUID,
        ai_service: AIService,
        *,
        refresh: bool = False,
    ) -> MeetingInsightsResponse:
        stmt = (
            select(Meeting)
            .options(joinedload(Meeting.transcript), joinedload(Meeting.summary))
            .where(Meeting.id == meeting_id)
        )
        meeting = self.db.scalar(stmt)
        if not meeting:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Meeting not found")

        self._assert_manager_can_view_meeting(actor, meeting)
        if not meeting.transcript:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Transcript not found")

        if meeting.summary and not refresh:
            cached = self._summary_to_insights(meeting_id, meeting.summary, cached=True)
            return cached.model_copy(update={"open_web_ui_url": ai_service.open_web_ui_url()})

        if meeting.summary and refresh:
            self.db.delete(meeting.summary)
            self.db.flush()

        generated = await ai_service.generate_transcript_insights(
            meeting.transcript.transcript_text,
            language=meeting.transcript.language,
        )

        key_insights = generated.get("key_insights") or []
        follow_up = generated.get("follow_up")
        if key_insights:
            insight_block = "KEY_INSIGHTS:\n" + "\n".join(f"- {item}" for item in key_insights)
            follow_up = f"{follow_up}\n\n{insight_block}".strip() if follow_up else insight_block

        action_items_payload = [{"text": item} for item in generated.get("action_items") or []]
        summary_row = Summary(
            meeting_id=meeting.id,
            summary=generated.get("summary") or "No summary available.",
            mom=generated.get("mom"),
            action_items=action_items_payload or None,
            sentiment=generated.get("sentiment"),
            follow_up=follow_up,
        )
        self.db.add(summary_row)
        self.db.commit()
        self.db.refresh(summary_row)

        response = self._summary_to_insights(meeting_id, summary_row, cached=False)
        return response.model_copy(
            update={
                "model": generated.get("model"),
                "provider": generated.get("provider", "ollama"),
                "open_web_ui_url": ai_service.open_web_ui_url(),
            }
        )
