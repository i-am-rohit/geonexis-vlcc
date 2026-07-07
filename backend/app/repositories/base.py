"""Generic repository pattern base class."""

from __future__ import annotations

from typing import Any, Generic, TypeVar
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.mixins import Base

ModelT = TypeVar("ModelT", bound=Base)


class BaseRepository(Generic[ModelT]):
    """Base CRUD repository."""

    def __init__(self, db: Session, model: type[ModelT]) -> None:
        self.db = db
        self.model = model

    def get_by_id(self, entity_id: UUID) -> ModelT | None:
        """Fetch a single entity by primary key."""
        return self.db.get(self.model, entity_id)

    def list_all(self, *, skip: int = 0, limit: int = 100) -> list[ModelT]:
        """List entities with pagination."""
        stmt = select(self.model).offset(skip).limit(limit)
        return list(self.db.scalars(stmt).all())

    def add(self, entity: ModelT) -> ModelT:
        """Persist a new entity."""
        self.db.add(entity)
        self.db.commit()
        self.db.refresh(entity)
        return entity

    def create(self, **kwargs: Any) -> ModelT:
        """Create and persist a new entity."""
        entity = self.model(**kwargs)
        return self.add(entity)

    def update(self, entity: ModelT, **kwargs: Any) -> ModelT:
        """Update and persist an existing entity."""
        for key, value in kwargs.items():
            setattr(entity, key, value)
        self.db.add(entity)
        self.db.commit()
        self.db.refresh(entity)
        return entity

    def delete(self, entity: ModelT) -> None:
        """Delete an entity."""
        self.db.delete(entity)
        self.db.commit()

    def soft_delete(self, entity: ModelT) -> ModelT:
        """Soft delete for entities using SoftDeleteMixin."""
        if hasattr(entity, "is_deleted"):
            setattr(entity, "is_deleted", True)
        if hasattr(entity, "deleted_at"):
            from datetime import datetime, timezone

            setattr(entity, "deleted_at", datetime.now(timezone.utc))
        self.db.add(entity)
        self.db.commit()
        self.db.refresh(entity)
        return entity
