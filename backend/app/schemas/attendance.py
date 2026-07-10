"""Attendance API schemas."""

from __future__ import annotations

from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, Field


class AttendanceActionRequest(BaseModel):
    latitude: float | None = None
    longitude: float | None = None
    address: str | None = Field(default=None, max_length=255)


class AttendanceLocationTrackRequest(BaseModel):
    latitude: float
    longitude: float
    address: str | None = Field(default=None, max_length=255)


class AttendanceLocationPointItem(BaseModel):
    id: UUID
    latitude: float
    longitude: float
    place_name: str | None = None
    source: str
    recorded_at: datetime


class AttendanceTodayResponse(BaseModel):
    status: str
    selfie_url: str | None = None
    login_time: datetime | None = None
    login_place: str | None = None
    logout_time: datetime | None = None
    logout_place: str | None = None
    total_working_seconds: int | None = None


class AttendanceHistoryItem(BaseModel):
    id: UUID
    date: date
    checkin_time: datetime | None = None
    checkout_time: datetime | None = None
    total_working_seconds: int | None = None
    status: str
    checkin_place: str | None = None
    checkout_place: str | None = None


class AttendanceHistoryResponse(BaseModel):
    records: list[AttendanceHistoryItem]
    from_date: date
    to_date: date
    limit: int
