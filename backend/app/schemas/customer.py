"""Customer API schemas."""

from __future__ import annotations

from uuid import UUID

from pydantic import BaseModel, Field


class CustomerResponse(BaseModel):
    id: UUID
    customer_code: str
    name: str
    phone: str | None = None
    email: str | None = None
    address: str | None = None
    city: str | None = None
    state: str | None = None


class CreateCustomerRequest(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    phone: str | None = Field(default=None, max_length=20)
    email: str | None = Field(default=None, max_length=255)
    address: str | None = None
    city: str | None = Field(default=None, max_length=100)
    state: str | None = Field(default=None, max_length=100)
