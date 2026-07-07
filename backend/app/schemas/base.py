"""Base Pydantic schemas shared across API modules."""

from __future__ import annotations

from typing import Any, Generic, TypeVar

from pydantic import BaseModel, Field

T = TypeVar("T")


class HealthResponse(BaseModel):
    """Health check response."""

    status: str = "ok"
    version: str
    environment: str
    database: str = "unknown"


class VersionResponse(BaseModel):
    """API version response."""

    name: str
    version: str
    api_prefix: str


class ErrorDetail(BaseModel):
    """Structured error detail."""

    code: str
    message: str
    field: str | None = None


class ErrorResponse(BaseModel):
    """Standard error envelope."""

    success: bool = False
    error: ErrorDetail


class CommonResponse(BaseModel, Generic[T]):
    """Standard success envelope."""

    success: bool = True
    message: str = "OK"
    data: T | None = None


class PaginationParams(BaseModel):
    """Query pagination parameters."""

    page: int = Field(default=1, ge=1)
    page_size: int = Field(default=20, ge=1, le=100)


class PaginationMeta(BaseModel):
    """Pagination metadata."""

    page: int
    page_size: int
    total_items: int
    total_pages: int


class PaginatedResponse(BaseModel, Generic[T]):
    """Paginated list response."""

    success: bool = True
    data: list[T]
    pagination: PaginationMeta
    message: str = "OK"


class MessageResponse(BaseModel):
    """Simple message response."""

    message: str
    details: dict[str, Any] | None = None
