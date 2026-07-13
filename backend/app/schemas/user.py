"""User management schemas for manager portal."""

from __future__ import annotations

from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field

from app.utils.validators import DevEmailStr


class CreateUserRequest(BaseModel):
    employee_id: str = Field(min_length=3, max_length=32)
    full_name: str = Field(min_length=2, max_length=120)
    email: DevEmailStr
    password: str = Field(min_length=8, max_length=64)
    role: Literal["executive", "manager"] = "executive"
    manager_id: UUID | None = None
    department: str | None = Field(default=None, max_length=100)
    designation: str | None = Field(default=None, max_length=100)
    phone: str | None = Field(default=None, max_length=20)
    state: str | None = Field(default=None, max_length=120)
    work_location: str | None = Field(default=None, max_length=120)


class UpdateUserRequest(BaseModel):
    full_name: str | None = Field(default=None, min_length=2, max_length=120)
    email: DevEmailStr | None = None
    phone: str | None = Field(default=None, max_length=20)
    department: str | None = Field(default=None, max_length=100)
    designation: str | None = Field(default=None, max_length=100)
    state: str | None = Field(default=None, max_length=120)
    work_location: str | None = Field(default=None, max_length=120)
    manager_id: UUID | None = None
    is_active: bool | None = None
    password: str | None = Field(default=None, min_length=8, max_length=64)


class ExecutiveResponse(BaseModel):
    id: UUID
    employee_id: str
    full_name: str
    email: str
    phone: str | None = None
    role: str
    department: str | None = None
    designation: str | None = None
    state: str | None = None
    work_location: str | None = None
    manager_id: UUID | None = None
    manager_name: str | None = None
    manager_ids: list[UUID] = Field(default_factory=list)
    manager_names: list[str] = Field(default_factory=list)
    is_active: bool
    last_login: datetime | None = None
    last_logout: datetime | None = None
    checkin_time: datetime | None = None
    checkout_time: datetime | None = None
    is_checked_in: bool = False
    created_at: datetime


class UserActivityItem(BaseModel):
    id: UUID
    activity_type: str
    place_name: str | None = None
    occurred_at: datetime
    latitude: float | None = None
    longitude: float | None = None


class CheckInItem(BaseModel):
    id: UUID
    checkin_time: datetime
    checkout_time: datetime | None = None
    latitude: float | None = None
    longitude: float | None = None
    checkout_latitude: float | None = None
    checkout_longitude: float | None = None
    checkin_place: str | None = None
    checkout_place: str | None = None
    route_places: list["AttendanceRoutePlaceItem"] = Field(default_factory=list)


class AttendanceRoutePlaceItem(BaseModel):
    id: UUID
    latitude: float
    longitude: float
    place_name: str | None = None
    source: str
    recorded_at: datetime


class UserTrackResponse(BaseModel):
    user: ExecutiveResponse
    activities: list[UserActivityItem]
    checkins: list[CheckInItem]
    route_places: list[AttendanceRoutePlaceItem] = Field(default_factory=list)
    half_hour_places: list[AttendanceRoutePlaceItem] = Field(default_factory=list)
    filter_date: date | None = None


class ActivityDaySummary(BaseModel):
    date: date
    activity_count: int = 0
    has_check_in: bool = False
    has_check_out: bool = False
    checkin_time: datetime | None = None
    checkout_time: datetime | None = None
    checkin_place: str | None = None
    checkout_place: str | None = None


class UserActivitySummaryResponse(BaseModel):
    user: ExecutiveResponse
    days: list[ActivityDaySummary]
    from_date: date
    to_date: date


class ManagerTeamMemberResponse(ExecutiveResponse):
    is_assigned: bool = False


class ManagerTeamResponse(BaseModel):
    manager: ExecutiveResponse
    executives: list[ManagerTeamMemberResponse]


class ManagerTeamBulkAssignRequest(BaseModel):
    executive_ids: list[UUID] = Field(default_factory=list)
    assign: bool = True
