"""Authentication package."""

from app.auth.dependencies import (
    RequireExecutive,
    RequireManager,
    RequireManagerOrSuperAdmin,
    RequireSuperAdmin,
    get_current_user,
)
from app.auth.jwt import create_access_token, create_refresh_token, decode_token
from app.auth.middleware import AuthenticationMiddleware, AuthorizationMiddleware
from app.auth.password import hash_password, verify_password
from app.auth.permissions import ROLE_PERMISSIONS, has_permission, normalize_role

__all__ = [
    "create_access_token",
    "create_refresh_token",
    "decode_token",
    "hash_password",
    "verify_password",
    "get_current_user",
    "RequireSuperAdmin",
    "RequireManager",
    "RequireExecutive",
    "RequireManagerOrSuperAdmin",
    "AuthenticationMiddleware",
    "AuthorizationMiddleware",
    "ROLE_PERMISSIONS",
    "has_permission",
    "normalize_role",
]
