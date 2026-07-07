"""Customer service implementation."""

from __future__ import annotations

from uuid import UUID

from sqlalchemy.orm import Session

from app.models.entities import Customer
from app.repositories.customer_repository import CustomerRepository


class CustomerService:
    """Customer service for future CRM module."""

    def __init__(self, db: Session) -> None:
        self.db = db
        self.customer_repository = CustomerRepository(db)

    def list_assigned_customers(self, executive_id: UUID) -> list[Customer]:
        return self.customer_repository.list_by_executive(executive_id)

    # TODO: add create/update/delete operations when customer APIs are enabled.
