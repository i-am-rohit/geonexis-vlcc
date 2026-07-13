"""Customer repository implementation."""

from __future__ import annotations

from uuid import UUID

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.entities import Customer
from app.repositories.base import BaseRepository


class CustomerRepository(BaseRepository[Customer]):
    """Repository for Customer persistence operations."""

    def __init__(self, db: Session) -> None:
        super().__init__(db, Customer)

    def get_by_id(self, customer_id: UUID) -> Customer | None:
        stmt = select(Customer).where(Customer.id == customer_id, Customer.is_deleted.is_(False))
        return self.db.scalar(stmt)

    def get_by_code(self, customer_code: str) -> Customer | None:
        stmt = select(Customer).where(Customer.customer_code == customer_code, Customer.is_deleted.is_(False))
        return self.db.scalar(stmt)

    def list_by_executive(self, executive_id: UUID) -> list[Customer]:
        stmt = select(Customer).where(
            Customer.assigned_executive_id == executive_id,
            Customer.is_deleted.is_(False),
        )
        return list(self.db.scalars(stmt).all())
