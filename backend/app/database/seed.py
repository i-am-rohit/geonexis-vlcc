"""Seed script for initial role-based users."""

from __future__ import annotations

from sqlalchemy.orm import Session

from app.auth.password import hash_password
from app.database.session import SessionLocal
from app.models.entities import User
from app.utils.enums import UserRole


def seed_users(db: Session) -> None:
    """Insert initial SUPER_ADMIN, MANAGER, and EXECUTIVE users."""
    users = [
        {
            "employee_id": "ADMIN001",
            "full_name": "System Super Admin",
            "email": "admin@geonexis.local",
            "role": UserRole.SUPER_ADMIN.value,
            "department": "Administration",
            "designation": "Super Admin",
            "password": "Admin@123",
        },
        {
            "employee_id": "MGR001",
            "full_name": "Default Manager",
            "email": "manager@geonexis.local",
            "role": UserRole.MANAGER.value,
            "department": "Field Operations",
            "designation": "Manager",
            "password": "Manager@123",
        },
        {
            "employee_id": "EXE001",
            "full_name": "Default Executive",
            "email": "executive@geonexis.local",
            "role": UserRole.EXECUTIVE.value,
            "department": "Field Team",
            "designation": "Executive",
            "password": "Executive@123",
        },
    ]

    manager_id = None
    for payload in users:
        existing = db.query(User).filter(User.employee_id == payload["employee_id"]).first()
        if existing:
            if existing.employee_id == "MGR001":
                manager_id = existing.id
            continue
        user = User(
            employee_id=payload["employee_id"],
            full_name=payload["full_name"],
            email=payload["email"],
            password_hash=hash_password(payload["password"]),
            role=payload["role"],
            department=payload["department"],
            designation=payload["designation"],
            manager_id=manager_id if payload["employee_id"] == "EXE001" else None,
            is_active=True,
        )
        db.add(user)
        db.flush()
        if user.employee_id == "MGR001":
            manager_id = user.id
    db.commit()


def run_seed() -> None:
    db = SessionLocal()
    try:
        seed_users(db)
    finally:
        db.close()


if __name__ == "__main__":
    run_seed()
