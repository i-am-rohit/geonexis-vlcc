"""Pydantic schema package."""

from app.schemas.base import (
    CommonResponse,
    ErrorDetail,
    ErrorResponse,
    HealthResponse,
    MessageResponse,
    PaginatedResponse,
    PaginationMeta,
    PaginationParams,
    VersionResponse,
)
from app.schemas.auth import (
    ChangePasswordRequest,
    FaceLoginRequest,
    LoginRequest,
    LogoutRequest,
    RefreshTokenRequest,
    TokenPairResponse,
    UserProfileResponse,
)

__all__ = [
    "CommonResponse",
    "ErrorDetail",
    "ErrorResponse",
    "HealthResponse",
    "MessageResponse",
    "PaginatedResponse",
    "PaginationMeta",
    "PaginationParams",
    "VersionResponse",
    "LoginRequest",
    "LogoutRequest",
    "RefreshTokenRequest",
    "ChangePasswordRequest",
    "FaceLoginRequest",
    "TokenPairResponse",
    "UserProfileResponse",
]
