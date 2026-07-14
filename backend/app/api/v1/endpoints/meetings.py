"""Executive meeting endpoints."""

from __future__ import annotations

from uuid import UUID

from fastapi import APIRouter, BackgroundTasks, Depends, File, Form, Query, UploadFile

from app.auth.dependencies import RequireExecutive
from app.core.dependencies import get_meeting_service, get_speech_service
from app.models.entities import User
from app.schemas.base import CommonResponse
from app.schemas.meeting import (
    CompleteMeetingRequest,
    MeetingListResponse,
    MeetingResponse,
    StartMeetingRequest,
    TranscribeAudioResponse,
)
from app.services.ai_service import AIService
from app.services.meeting_service import MeetingService
from app.services.speech_service import SpeechService

router = APIRouter(prefix="/meetings", tags=["Meetings"])


async def _generate_meeting_insights_background(meeting_id: UUID) -> None:
    """Run AI insights on a fresh DB session after the HTTP request completes."""
    from app.database.session import SessionLocal

    db = SessionLocal()
    try:
        meeting_service = MeetingService(db)
        ai_service = AIService(db)
        await meeting_service.auto_generate_insights_on_complete(meeting_id, ai_service)
    finally:
        db.close()


@router.post("", response_model=CommonResponse[MeetingResponse])
async def start_meeting(
    payload: StartMeetingRequest,
    user: User = Depends(RequireExecutive),
    meeting_service: MeetingService = Depends(get_meeting_service),
) -> CommonResponse[MeetingResponse]:
    meeting = meeting_service.start_meeting(user, payload)
    return CommonResponse(message="Meeting started", data=meeting)


@router.post("/{meeting_id}/transcribe", response_model=CommonResponse[TranscribeAudioResponse])
async def transcribe_meeting_audio(
    meeting_id: UUID,
    audio: UploadFile = File(...),
    language_hint: str | None = Form(default=None),
    previous_text: str | None = Form(default=None),
    user: User = Depends(RequireExecutive),
    meeting_service: MeetingService = Depends(get_meeting_service),
    speech_service: SpeechService = Depends(get_speech_service),
) -> CommonResponse[TranscribeAudioResponse]:
    """Transcribe a short in-memory audio chunk (faster-whisper multilingual or optional OpenAI Whisper)."""
    meeting_service.assert_active_meeting_for_transcription(user, meeting_id)
    audio_bytes = await audio.read()
    text, language = await speech_service.transcribe_audio(
        audio_bytes,
        filename=audio.filename or "chunk.wav",
        mime_type=audio.content_type or "audio/wav",
        language_hint=language_hint,
        previous_text=previous_text,
    )
    return CommonResponse(
        message="Transcribed",
        data=TranscribeAudioResponse(text=text, language=language),
    )


@router.post("/{meeting_id}/complete", response_model=CommonResponse[MeetingResponse])
async def complete_meeting(
    meeting_id: UUID,
    payload: CompleteMeetingRequest,
    background_tasks: BackgroundTasks,
    user: User = Depends(RequireExecutive),
    meeting_service: MeetingService = Depends(get_meeting_service),
) -> CommonResponse[MeetingResponse]:
    meeting = meeting_service.complete_meeting(user, meeting_id, payload)
    background_tasks.add_task(_generate_meeting_insights_background, meeting_id)
    return CommonResponse(message="Meeting completed and sent to your manager", data=meeting)


@router.get("", response_model=CommonResponse[MeetingListResponse])
async def list_my_meetings(
    limit: int = Query(default=20, ge=1, le=100),
    user: User = Depends(RequireExecutive),
    meeting_service: MeetingService = Depends(get_meeting_service),
) -> CommonResponse[MeetingListResponse]:
    meetings = meeting_service.list_my_meetings(user, limit=limit)
    return CommonResponse(message="Meetings loaded", data=meetings)
