"""Meeting and transcript API schemas."""

from __future__ import annotations

from datetime import date, datetime, time
from uuid import UUID

from pydantic import BaseModel, Field


class StartMeetingRequest(BaseModel):
    customer_id: UUID
    latitude: float | None = None
    longitude: float | None = None


class CompleteMeetingRequest(BaseModel):
    transcript_text: str = Field(min_length=1)
    language: str | None = None


class TranscribeAudioResponse(BaseModel):
    text: str
    language: str | None = None


class MeetingInsightsResponse(BaseModel):
    meeting_id: UUID
    summary: str
    mom: str | None = None
    action_items: list[str] = Field(default_factory=list)
    sentiment: str | None = None
    follow_up: str | None = None
    key_insights: list[str] = Field(default_factory=list)
    provider: str = "ollama"
    model: str | None = None
    open_web_ui_url: str | None = None
    cached: bool = False
    created_at: datetime | None = None


class TranscriptResponse(BaseModel):
    id: UUID
    meeting_id: UUID
    transcript_text: str
    language: str | None = None
    created_at: datetime


class MeetingResponse(BaseModel):
    id: UUID
    executive_id: UUID
    customer_id: UUID
    customer_name: str | None = None
    executive_name: str | None = None
    meeting_date: date
    start_time: time | None = None
    end_time: time | None = None
    status: str
    language: str | None = None
    gps_latitude: float | None = None
    gps_longitude: float | None = None
    duration_seconds: int | None = None
    transcript: TranscriptResponse | None = None


class MeetingListResponse(BaseModel):
    meetings: list[MeetingResponse]
