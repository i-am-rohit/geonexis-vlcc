"""Authentication and user schemas."""

from __future__ import annotations

from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, EmailStr, Field


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8, max_length=64)


class FaceLoginRequest(BaseModel):
    employee_id: str = Field(min_length=3, max_length=32)
    # TODO: integrate face login challenge token/payload.
    face_payload: str | None = None


class RefreshTokenRequest(BaseModel):
    refresh_token: str


class ChangePasswordRequest(BaseModel):
    current_password: str = Field(min_length=8, max_length=64)
    new_password: str = Field(min_length=8, max_length=64)


class TokenPairResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"


class UserProfileResponse(BaseModel):
    id: UUID
    employee_id: str
    full_name: str
    email: EmailStr
    role: str
    department: str | None = None
    designation: str | None = None
    is_active: bool
    last_login: datetime | None = None


class LogoutRequest(BaseModel):
    refresh_token: str | None = None
