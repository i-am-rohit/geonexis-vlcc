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


class ActivityType(str, Enum):
    """User activity events tracked for manager visibility."""

    LOGIN = "login"
    LOGOUT = "logout"
    CHECK_IN = "check_in"
    CHECK_OUT = "check_out"
    LOCATION = "location"
    MEETING = "meeting"


class LocationPointSource(str, Enum):
    """How an attendance route point was captured."""

    CHECK_IN = "check_in"
    TRACK = "track"
    CHECK_OUT = "check_out"
