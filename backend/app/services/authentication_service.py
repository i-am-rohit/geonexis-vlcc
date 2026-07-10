"""Authentication service implementation."""

from __future__ import annotations

from pathlib import Path

from fastapi import HTTPException, UploadFile, status
from sqlalchemy.orm import Session

from app.auth.jwt import create_access_token, create_refresh_token, decode_token
from app.auth.password import hash_password, verify_password
from app.models.entities import User
from app.repositories.user_repository import UserRepository
from app.schemas.auth import LoginResponse, TokenPairResponse, UserProfileResponse
from app.auth.user_profile import user_to_profile_response
from app.utils.enums import UserRole
from app.services.activity_tracking_service import ActivityTrackingService
from app.services.face_recognition_service import FaceRecognitionError, FaceRecognitionService
from app.utils.validators import is_strong_password


class AuthenticationService:
    """Handles login, refresh, password rotation, and auth placeholders."""

    def __init__(self, db: Session) -> None:
        self.db = db
        self.user_repository = UserRepository(db)
        self.activity_tracking = ActivityTrackingService(db)

    def login(self, email: str, password: str) -> LoginResponse:
        user = self.user_repository.get_by_email(email)
        if not user or not verify_password(password, user.password_hash):
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Incorrect credentials")
        if not user.is_active or user.is_deleted:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="User not active")

        self.activity_tracking.record_login(user)
        self.db.refresh(user)

        return LoginResponse(
            access_token=create_access_token(user.email, user.role),
            refresh_token=create_refresh_token(user.email, user.role),
            user=user_to_profile_response(user),
        )

    def refresh(self, refresh_token: str) -> TokenPairResponse:
        payload = decode_token(refresh_token)
        if payload.get("type") != "refresh":
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid refresh token")
        email = payload.get("sub")
        role = payload.get("role")
        user = self.user_repository.get_by_email(email)
        if not user or not user.is_active or user.is_deleted:
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid refresh subject")
        return TokenPairResponse(
            access_token=create_access_token(email, role),
            refresh_token=create_refresh_token(email, role),
        )

    def logout(self, user: User, refresh_token: str | None = None) -> None:
        # TODO: Persist token revocation list in Redis/DB.
        _ = refresh_token
        self.activity_tracking.record_logout(user)

    def change_password(self, user: User, current_password: str, new_password: str) -> None:
        if not verify_password(current_password, user.password_hash):
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Current password is invalid")
        if not is_strong_password(new_password):
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Weak new password")
        user.password_hash = hash_password(new_password)
        self.db.add(user)
        self.db.commit()

    def face_login(self, employee_id: str, face_payload: str | None) -> TokenPairResponse:
        # TODO: Integrate InsightFace verification in future phase.
        _ = face_payload
        user = self.user_repository.get_by_employee_id(employee_id)
        if not user:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
        if user.role not in {UserRole.EXECUTIVE.value, UserRole.MANAGER.value, UserRole.SUPER_ADMIN.value}:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Role not permitted")
        return TokenPairResponse(
            access_token=create_access_token(user.email, user.role),
            refresh_token=create_refresh_token(user.email, user.role),
        )

    async def enroll_face(
        self,
        user: User,
        selfie: UploadFile,
        *,
        uploads_root: Path,
        face_service: FaceRecognitionService,
    ) -> UserProfileResponse:
        if user.role != UserRole.EXECUTIVE.value:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Only executives can enroll a face")
        if not user.is_active or user.is_deleted:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="User not active")

        content = await selfie.read()
        if not content:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Empty selfie upload")

        try:
            face_service.embedding_from_bytes(content)
        except FaceRecognitionError as exc:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

        user.face_embedding_path = face_service.save_reference_image(user.id, content, uploads_root)
        self.db.add(user)
        self.db.commit()
        self.db.refresh(user)
        return user_to_profile_response(user)
