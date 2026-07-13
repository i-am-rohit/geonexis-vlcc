"""Authentication and user schemas."""

from __future__ import annotations

from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, Field, model_validator

from app.utils.validators import DevEmailStr


class LoginRequest(BaseModel):
    email: DevEmailStr | None = None
    employee_id: str | None = Field(default=None, min_length=3, max_length=32)
    password: str = Field(min_length=8, max_length=64)

    @model_validator(mode="after")
    def require_identifier(self) -> "LoginRequest":
        if not self.email and not self.employee_id:
            raise ValueError("Email or employee ID is required")
        return self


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
    email: DevEmailStr
    role: str
    department: str | None = None
    designation: str | None = None
    phone: str | None = None
    is_active: bool
    face_enrolled: bool = False
    profile_photo_url: str | None = None
    needs_profile_setup: bool = False
    last_login: datetime | None = None


class UpdateMyProfileRequest(BaseModel):
    full_name: str = Field(min_length=2, max_length=120)
    phone: str = Field(min_length=10, max_length=20)


class LoginResponse(TokenPairResponse):
    """Login payload includes profile to avoid a second /me round trip."""

    user: UserProfileResponse


class LogoutRequest(BaseModel):
    refresh_token: str | None = None
