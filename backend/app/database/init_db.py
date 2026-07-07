"""Database initialization utilities."""

from __future__ import annotations

from sqlalchemy import text

from app.database.session import engine
from app.utils.logger import get_logger

logger = get_logger(__name__)


def init_database() -> None:
    """Initialize database connectivity.

    TODO: Replace with Alembic migrations for production schema management.
    """
    logger.info("database.init.start")
    # Base.metadata.create_all(bind=engine)  # Use Alembic only in production
    logger.info("database.init.ready")


def check_database_connection() -> bool:
    """Verify database connectivity for health checks."""
    try:
        with engine.connect() as connection:
            connection.execute(text("SELECT 1"))
        return True
    except Exception:
        logger.exception("database.connection.failed")
        return False
