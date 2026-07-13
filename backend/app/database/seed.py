"""Seed script for initial role-based users."""

from __future__ import annotations

from sqlalchemy.orm import Session

from app.auth.password import hash_password
from app.database.session import SessionLocal
from app.models.entities import User
from app.utils.enums import UserRole

PRIMARY_SUPER_ADMIN_EMPLOYEE_ID = "ADMIN001"


def purge_non_super_admin_users(db: Session) -> None:
    """Soft-delete every account except the primary super admin."""
    primary = db.query(User).filter(User.employee_id == PRIMARY_SUPER_ADMIN_EMPLOYEE_ID).first()
    query = db.query(User).filter(User.is_deleted.is_(False))
    if primary:
        query = query.filter(User.id != primary.id)
    for user in query.all():
        user.is_deleted = True
        user.is_active = False
    db.commit()


def seed_users(db: Session) -> None:
    """Ensure a single SUPER_ADMIN account exists and remove all other seeded users."""
    purge_non_super_admin_users(db)

    payload = {
        "employee_id": PRIMARY_SUPER_ADMIN_EMPLOYEE_ID,
        "full_name": "System Super Admin",
        "email": "admin@geonexis.local",
        "role": UserRole.SUPER_ADMIN.value,
        "department": "Administration",
        "designation": "Super Admin",
        "state": "Delhi (NCT)",
        "work_location": "Head Office",
        "phone": "+91 90000 00001",
        "password": "Admin@123",
    }

    existing = db.query(User).filter(User.employee_id == payload["employee_id"]).first()
    if existing:
        existing.full_name = payload["full_name"]
        existing.email = payload["email"]
        existing.role = payload["role"]
        existing.department = payload["department"]
        existing.designation = payload["designation"]
        existing.phone = payload["phone"]
        existing.state = payload.get("state")
        existing.work_location = payload["work_location"]
        existing.password_hash = hash_password(payload["password"])
        existing.manager_id = None
        existing.is_active = True
        existing.is_deleted = False
    else:
        db.add(
            User(
                employee_id=payload["employee_id"],
                full_name=payload["full_name"],
                email=payload["email"],
                phone=payload["phone"],
                password_hash=hash_password(payload["password"]),
                role=payload["role"],
                department=payload["department"],
                designation=payload["designation"],
                state=payload.get("state"),
                work_location=payload["work_location"],
                manager_id=None,
                is_active=True,
            )
        )

    db.commit()


def run_seed() -> None:
    db = SessionLocal()
    try:
        seed_users(db)
    finally:
        db.close()


if __name__ == "__main__":
    run_seed()
