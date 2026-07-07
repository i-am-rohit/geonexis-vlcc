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

    def list_by_executive(self, executive_id: UUID) -> list[Customer]:
        stmt = select(Customer).where(
            Customer.assigned_executive_id == executive_id,
            Customer.is_deleted.is_(False),
        )
        return list(self.db.scalars(stmt).all())
