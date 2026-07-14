"""Idempotent bootstrap for Docker / first-run — never deletes existing users."""

from __future__ import annotations

from sqlalchemy.orm import Session

from app.auth.password import hash_password
from app.database.seed import PRIMARY_SUPER_ADMIN_EMPLOYEE_ID
from app.database.session import SessionLocal
from app.models.entities import User
from app.utils.enums import UserRole


def bootstrap_super_admin(db: Session) -> bool:
    """Ensure the primary super admin exists. Returns True if created or updated."""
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
        if existing.is_deleted:
            existing.is_deleted = False
            existing.is_active = True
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
        db.commit()
        return True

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
    return True


def run_bootstrap() -> None:
    db = SessionLocal()
    try:
        bootstrap_super_admin(db)
    finally:
        db.close()


if __name__ == "__main__":
    run_bootstrap()
