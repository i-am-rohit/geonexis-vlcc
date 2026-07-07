"""System-level API endpoints."""

from __future__ import annotations

from fastapi import APIRouter

from app.core.config import get_settings
from app.database.init_db import check_database_connection
from app.schemas.base import HealthResponse, VersionResponse

router = APIRouter(tags=["System"])


@router.get("/health", response_model=HealthResponse)
async def health() -> HealthResponse:
    """Application health check."""
    settings = get_settings()
    db_ok = check_database_connection()
    return HealthResponse(
        status="ok" if db_ok else "degraded",
        version=settings.app_version,
        environment=settings.app_env,
        database="connected" if db_ok else "disconnected",
    )


@router.get("/version", response_model=VersionResponse)
async def version() -> VersionResponse:
    """API version information."""
    settings = get_settings()
    return VersionResponse(
        name=settings.app_name,
        version=settings.app_version,
        api_prefix=settings.api_v1_prefix,
    )
