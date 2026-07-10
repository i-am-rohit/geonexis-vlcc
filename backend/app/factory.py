"""FastAPI application factory."""

from __future__ import annotations

from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

from app.api.v1.router import api_router
from app.auth.middleware import AuthenticationMiddleware, AuthorizationMiddleware
from app.core.config import get_settings
from app.core.exception_handlers import register_exception_handlers
from app.database.init_db import init_database
from app.middleware import (
    RequestLoggingMiddleware,
    setup_compression,
    setup_cors,
    setup_trusted_hosts,
)
from app.schemas.base import HealthResponse
from app.services.bonjour_service import start_bonjour, stop_bonjour
from app.utils.logger import get_logger, setup_logging

logger = get_logger(__name__)


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application startup and shutdown lifecycle."""
    settings = get_settings()
    logger.info("app.startup", environment=settings.app_env, version=settings.app_version)
    init_database()
    await start_bonjour()
    yield
    await stop_bonjour()
    logger.info("app.shutdown")


def create_app() -> FastAPI:
    """Create and configure the FastAPI application."""
    settings = get_settings()
    setup_logging()

    app = FastAPI(
        title=settings.app_name,
        version=settings.app_version,
        debug=settings.app_debug,
        lifespan=lifespan,
        docs_url="/docs" if not settings.is_production else None,
        redoc_url="/redoc" if not settings.is_production else None,
    )

    # Middleware (order matters — last added runs first)
    setup_cors(app)
    setup_compression(app)
    setup_trusted_hosts(app)
    app.add_middleware(RequestLoggingMiddleware)
    app.add_middleware(AuthorizationMiddleware)
    app.add_middleware(AuthenticationMiddleware)

    register_exception_handlers(app)

    # Routers
    app.include_router(api_router, prefix=settings.api_v1_prefix)
    app.mount("/uploads", StaticFiles(directory=str(settings.uploads_path)), name="uploads")

    @app.get("/health", response_model=HealthResponse, tags=["System"])
    async def root_health() -> HealthResponse:
        """Root-level health check (also available at /api/v1/health)."""
        from app.api.v1.endpoints.system import health

        return await health()

    return app
