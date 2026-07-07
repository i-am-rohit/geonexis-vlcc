"""Role-based permission placeholders."""

from __future__ import annotations

from app.utils.enums import UserRole

# TODO: Define granular permissions per module in Auth phase.

ROLE_PERMISSIONS: dict[UserRole, set[str]] = {
    UserRole.SUPER_ADMIN: {"*"},
    UserRole.MANAGER: {"dashboard:read", "transcript:read", "report:read"},
    UserRole.EXECUTIVE: {"meeting:write", "checkin:write", "profile:read"},
}


def has_permission(role: UserRole, permission: str) -> bool:
    """Check if a role has a given permission."""
    permissions = ROLE_PERMISSIONS.get(role, set())
    return "*" in permissions or permission in permissions


def normalize_role(raw_role: str) -> UserRole:
    """Convert role string to enum safely."""
    try:
        return UserRole(raw_role.lower())
    except ValueError as exc:
        raise ValueError("Invalid role") from exc
