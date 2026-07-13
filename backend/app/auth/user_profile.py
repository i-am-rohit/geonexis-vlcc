"""Map domain users to auth API schemas."""

from __future__ import annotations

from pathlib import Path

from app.models.entities import User
from app.schemas.auth import UserProfileResponse
from app.utils.enums import UserRole


def resolve_profile_photo_url(user: User, *, uploads_root: Path | None = None) -> str | None:
    if user.face_embedding_path:
        return f"/uploads/{user.face_embedding_path}".replace("\\", "/")
    if uploads_root is not None:
        profile_path = uploads_root / "profiles" / f"{user.id}.jpg"
        if profile_path.exists():
            return f"/uploads/profiles/{user.id}.jpg"
    return None


def user_to_profile_response(user: User, *, uploads_root: Path | None = None) -> UserProfileResponse:
    profile_photo_url = resolve_profile_photo_url(user, uploads_root=uploads_root)

    needs_profile_setup = user.role == UserRole.EXECUTIVE.value and (
        not user.face_embedding_path or not user.phone
    )

    return UserProfileResponse(
        id=user.id,
        employee_id=user.employee_id,
        full_name=user.full_name,
        email=user.email,
        role=user.role,
        department=user.department,
        designation=user.designation,
        phone=user.phone,
        is_active=user.is_active,
        face_enrolled=bool(user.face_embedding_path),
        profile_photo_url=profile_photo_url,
        needs_profile_setup=needs_profile_setup,
        last_login=user.last_login,
    )
