"""Map domain users to auth API schemas."""

from __future__ import annotations

from app.models.entities import User
from app.schemas.auth import UserProfileResponse


def user_to_profile_response(user: User) -> UserProfileResponse:
    return UserProfileResponse(
        id=user.id,
        employee_id=user.employee_id,
        full_name=user.full_name,
        email=user.email,
        role=user.role,
        department=user.department,
        designation=user.designation,
        is_active=user.is_active,
        face_enrolled=bool(user.face_embedding_path),
        last_login=user.last_login,
    )
