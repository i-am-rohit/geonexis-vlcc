"""Repository for executive-to-manager assignments."""

from __future__ import annotations

from uuid import UUID

from sqlalchemy import delete, select
from sqlalchemy.orm import Session, joinedload

from app.models.entities import ExecutiveManagerAssignment, User
from app.repositories.base import BaseRepository
from app.utils.enums import UserRole


class ExecutiveAssignmentRepository(BaseRepository[ExecutiveManagerAssignment]):
    """Persistence for many-to-many executive/manager links."""

    def __init__(self, db: Session) -> None:
        super().__init__(db, ExecutiveManagerAssignment)

    def list_manager_ids_for_executive(self, executive_id: UUID) -> list[UUID]:
        stmt = select(ExecutiveManagerAssignment.manager_id).where(
            ExecutiveManagerAssignment.executive_id == executive_id
        )
        return list(self.db.scalars(stmt).all())

    def list_executive_ids_for_manager(self, manager_id: UUID) -> list[UUID]:
        stmt = select(ExecutiveManagerAssignment.executive_id).where(
            ExecutiveManagerAssignment.manager_id == manager_id
        )
        return list(self.db.scalars(stmt).all())

    def is_assigned(self, *, executive_id: UUID, manager_id: UUID) -> bool:
        stmt = select(ExecutiveManagerAssignment.id).where(
            ExecutiveManagerAssignment.executive_id == executive_id,
            ExecutiveManagerAssignment.manager_id == manager_id,
        )
        return self.db.scalar(stmt) is not None

    def assign(self, *, executive_id: UUID, manager_id: UUID) -> ExecutiveManagerAssignment:
        existing = self.db.scalar(
            select(ExecutiveManagerAssignment).where(
                ExecutiveManagerAssignment.executive_id == executive_id,
                ExecutiveManagerAssignment.manager_id == manager_id,
            )
        )
        if existing:
            return existing
        row = ExecutiveManagerAssignment(executive_id=executive_id, manager_id=manager_id)
        self.db.add(row)
        self.db.flush()
        return row

    def unassign(self, *, executive_id: UUID, manager_id: UUID) -> bool:
        stmt = delete(ExecutiveManagerAssignment).where(
            ExecutiveManagerAssignment.executive_id == executive_id,
            ExecutiveManagerAssignment.manager_id == manager_id,
        )
        result = self.db.execute(stmt)
        self.db.flush()
        return result.rowcount > 0

    def clear_executive_assignments(self, executive_id: UUID) -> None:
        stmt = delete(ExecutiveManagerAssignment).where(
            ExecutiveManagerAssignment.executive_id == executive_id
        )
        self.db.execute(stmt)
        self.db.flush()

    def list_managers_for_executive(self, executive_id: UUID) -> list[User]:
        stmt = (
            select(User)
            .join(
                ExecutiveManagerAssignment,
                ExecutiveManagerAssignment.manager_id == User.id,
            )
            .where(
                ExecutiveManagerAssignment.executive_id == executive_id,
                User.is_deleted.is_(False),
            )
            .order_by(User.full_name)
        )
        return list(self.db.scalars(stmt).all())

    def list_executives_for_manager(self, manager_id: UUID) -> list[User]:
        stmt = (
            select(User)
            .join(
                ExecutiveManagerAssignment,
                ExecutiveManagerAssignment.executive_id == User.id,
            )
            .where(
                ExecutiveManagerAssignment.manager_id == manager_id,
                User.is_deleted.is_(False),
                User.role == UserRole.EXECUTIVE.value,
            )
            .options(joinedload(User.manager_links))
            .order_by(User.full_name)
        )
        return list(self.db.scalars(stmt).all())
