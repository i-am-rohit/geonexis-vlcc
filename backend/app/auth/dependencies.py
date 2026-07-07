"""FastAPI auth and RBAC dependencies."""

from __future__ import annotations

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from app.auth.jwt import TOKEN_TYPE_ACCESS, decode_token
from app.database.session import get_db
from app.models.entities import User
from app.repositories.user_repository import UserRepository
from app.utils.enums import UserRole

bearer_scheme = HTTPBearer(auto_error=False)


def _get_user_from_token(token: str, db: Session) -> User:
    try:
        payload = decode_token(token)
    except ValueError as exc:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid token") from exc
    if payload.get("type") != TOKEN_TYPE_ACCESS:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid access token")
    subject = payload.get("sub")
    if not subject:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Token subject missing")
    user = UserRepository(db).get_by_email(subject)
    if not user or not user.is_active or user.is_deleted:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="User inactive or missing")
    return user


async def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    db: Session = Depends(get_db),
) -> User:
    """Resolve current user from bearer token."""
    if not credentials:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Authorization required")
    return _get_user_from_token(credentials.credentials, db)


def _require_role(*roles: UserRole):
    async def dependency(user: User = Depends(get_current_user)) -> User:
        if user.role not in {role.value for role in roles}:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Insufficient role")
        return user

    return dependency


RequireSuperAdmin = _require_role(UserRole.SUPER_ADMIN)
RequireManager = _require_role(UserRole.MANAGER)
RequireExecutive = _require_role(UserRole.EXECUTIVE)
RequireManagerOrSuperAdmin = _require_role(UserRole.MANAGER, UserRole.SUPER_ADMIN)
