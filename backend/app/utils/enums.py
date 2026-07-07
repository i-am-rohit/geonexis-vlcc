"""Domain enumerations."""

from __future__ import annotations

from enum import Enum


class UserRole(str, Enum):
    """User role placeholders for RBAC."""

    SUPER_ADMIN = "super_admin"
    MANAGER = "manager"
    EXECUTIVE = "executive"


class Environment(str, Enum):
    DEVELOPMENT = "development"
    TESTING = "testing"
    PRODUCTION = "production"


class MeetingStatus(str, Enum):
    """TODO: Use in Meeting module."""

    SCHEDULED = "scheduled"
    IN_PROGRESS = "in_progress"
    COMPLETED = "completed"
    CANCELLED = "cancelled"
