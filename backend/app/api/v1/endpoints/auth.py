"""Authentication endpoints."""

from __future__ import annotations

from fastapi import APIRouter, Depends

from app.auth.dependencies import get_current_user
from app.core.dependencies import get_authentication_service
from app.models.entities import User
from app.schemas.auth import (
    ChangePasswordRequest,
    FaceLoginRequest,
    LoginRequest,
    LogoutRequest,
    RefreshTokenRequest,
    TokenPairResponse,
    UserProfileResponse,
)
from app.schemas.base import MessageResponse
from app.services.authentication_service import AuthenticationService

router = APIRouter(prefix="/auth", tags=["Auth"])


@router.post("/login", response_model=TokenPairResponse)
async def login(
    payload: LoginRequest,
    auth_service: AuthenticationService = Depends(get_authentication_service),
) -> TokenPairResponse:
    return auth_service.login(payload.email, payload.password)


@router.post("/logout", response_model=MessageResponse)
async def logout(
    payload: LogoutRequest,
    user: User = Depends(get_current_user),
    auth_service: AuthenticationService = Depends(get_authentication_service),
) -> MessageResponse:
    auth_service.logout(user, payload.refresh_token)
    return MessageResponse(message="Logged out")


@router.post("/refresh", response_model=TokenPairResponse)
async def refresh(
    payload: RefreshTokenRequest,
    auth_service: AuthenticationService = Depends(get_authentication_service),
) -> TokenPairResponse:
    return auth_service.refresh(payload.refresh_token)


@router.post("/change-password", response_model=MessageResponse)
async def change_password(
    payload: ChangePasswordRequest,
    user: User = Depends(get_current_user),
    auth_service: AuthenticationService = Depends(get_authentication_service),
) -> MessageResponse:
    auth_service.change_password(user, payload.current_password, payload.new_password)
    return MessageResponse(message="Password updated")


@router.post("/face-login", response_model=TokenPairResponse)
async def face_login(
    payload: FaceLoginRequest,
    auth_service: AuthenticationService = Depends(get_authentication_service),
) -> TokenPairResponse:
    return auth_service.face_login(payload.employee_id, payload.face_payload)


@router.get("/me", response_model=UserProfileResponse)
async def me(user: User = Depends(get_current_user)) -> UserProfileResponse:
    return UserProfileResponse(
        id=user.id,
        employee_id=user.employee_id,
        full_name=user.full_name,
        email=user.email,
        role=user.role,
        department=user.department,
        designation=user.designation,
        is_active=user.is_active,
        last_login=user.last_login,
    )
