"""Authentication endpoints."""

from __future__ import annotations

from fastapi import APIRouter, Depends, File, Form, UploadFile

from app.auth.dependencies import RequireExecutive, get_current_user
from app.core.config import get_settings
from app.core.dependencies import get_authentication_service, get_face_recognition_service
from app.services.face_recognition_service import FaceRecognitionService
from app.models.entities import User
from app.schemas.auth import (
    ChangePasswordRequest,
    LoginRequest,
    LoginResponse,
    LogoutRequest,
    RefreshTokenRequest,
    TokenPairResponse,
    UpdateMyProfileRequest,
    UserProfileResponse,
)
from app.auth.user_profile import user_to_profile_response
from app.schemas.base import MessageResponse
from app.services.authentication_service import AuthenticationService

router = APIRouter(prefix="/auth", tags=["Auth"])


@router.post("/login", response_model=LoginResponse)
async def login(
    payload: LoginRequest,
    auth_service: AuthenticationService = Depends(get_authentication_service),
) -> LoginResponse:
    return auth_service.login(
        email=payload.email,
        employee_id=payload.employee_id,
        password=payload.password,
    )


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


@router.post("/face-login", response_model=LoginResponse)
async def face_login(
    employee_id: str = Form(...),
    selfie: UploadFile = File(...),
    auth_service: AuthenticationService = Depends(get_authentication_service),
    face_service: FaceRecognitionService = Depends(get_face_recognition_service),
) -> LoginResponse:
    settings = get_settings()
    return await auth_service.face_login(
        employee_id,
        selfie,
        uploads_root=settings.uploads_path,
        face_service=face_service,
    )


@router.get("/me", response_model=UserProfileResponse)
async def me(user: User = Depends(get_current_user)) -> UserProfileResponse:
    settings = get_settings()
    return user_to_profile_response(user, uploads_root=settings.uploads_path)


@router.patch("/me", response_model=UserProfileResponse)
async def update_my_profile(
    payload: UpdateMyProfileRequest,
    user: User = Depends(RequireExecutive),
    auth_service: AuthenticationService = Depends(get_authentication_service),
) -> UserProfileResponse:
    return auth_service.update_my_profile(user, payload.full_name, payload.phone)


@router.post("/verify-face", response_model=UserProfileResponse)
async def verify_face(
    selfie: UploadFile = File(...),
    user: User = Depends(RequireExecutive),
    auth_service: AuthenticationService = Depends(get_authentication_service),
    face_service: FaceRecognitionService = Depends(get_face_recognition_service),
) -> UserProfileResponse:
    settings = get_settings()
    return await auth_service.verify_face(
        user,
        selfie,
        uploads_root=settings.uploads_path,
        face_service=face_service,
    )


@router.post("/enroll-face", response_model=UserProfileResponse)
async def enroll_face(
    selfie: UploadFile = File(...),
    user: User = Depends(RequireExecutive),
    auth_service: AuthenticationService = Depends(get_authentication_service),
    face_service: FaceRecognitionService = Depends(get_face_recognition_service),
) -> UserProfileResponse:
    settings = get_settings()
    return await auth_service.enroll_face(
        user,
        selfie,
        uploads_root=settings.uploads_path,
        face_service=face_service,
    )


@router.post("/me/profile-photo", response_model=UserProfileResponse)
async def upload_profile_photo(
    photo: UploadFile = File(...),
    user: User = Depends(get_current_user),
    auth_service: AuthenticationService = Depends(get_authentication_service),
) -> UserProfileResponse:
    settings = get_settings()
    return await auth_service.upload_profile_photo(
        user,
        photo,
        uploads_root=settings.uploads_path,
    )
