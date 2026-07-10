"""Seed script for initial role-based users."""

from __future__ import annotations

from datetime import datetime, timedelta, timezone

from sqlalchemy.orm import Session

from app.auth.password import hash_password
from app.database.session import SessionLocal
from app.models.entities import CheckIn, User, UserActivity
from app.utils.enums import ActivityType, UserRole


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
            "state": "Delhi (NCT)",
            "work_location": "Head Office",
            "phone": "+91 90000 00001",
            "password": "Admin@123",
        },
        {
            "employee_id": "MGR001",
            "full_name": "Default Admin Manager",
            "email": "manager@geonexis.local",
            "role": UserRole.SUPER_ADMIN.value,
            "department": "Administration",
            "designation": "Admin Manager",
            "state": "Maharashtra",
            "work_location": "Mumbai Regional Office",
            "phone": "+91 90000 00002",
            "password": "Manager@123",
        },
        {
            "employee_id": "EXE001",
            "full_name": "Default Executive",
            "email": "executive@geonexis.local",
            "role": UserRole.EXECUTIVE.value,
            "department": "Field Team",
            "designation": "Executive",
            "state": "Delhi (NCT)",
            "work_location": "South Delhi Territory",
            "phone": "+91 90000 00003",
            "password": "Executive@123",
        },
    ]

    manager_id = None
    executive_id = None
    for payload in users:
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
            existing.is_active = True
            existing.is_deleted = False
            if existing.employee_id == "MGR001":
                manager_id = existing.id
            if existing.employee_id == "EXE001":
                executive_id = existing.id
            continue
        user = User(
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
            manager_id=manager_id if payload["employee_id"] == "EXE001" else None,
            is_active=True,
        )
        db.add(user)
        db.flush()
        if user.employee_id == "MGR001":
            manager_id = user.id
        if user.employee_id == "EXE001":
            executive_id = user.id
    db.commit()
    seed_sample_tracking(db, executive_id)


def seed_sample_tracking(db: Session, executive_id) -> None:
    if executive_id is None:
        return

    executive = db.get(User, executive_id)
    if not executive:
        return

    place_label = ", ".join(
        part for part in (executive.work_location, executive.state) if part
    ) or executive.work_location

    now = datetime.now(timezone.utc)
    if not db.query(UserActivity).filter(UserActivity.user_id == executive_id).first():
        activities = [
            (ActivityType.LOGIN.value, now - timedelta(hours=8), place_label),
            (ActivityType.CHECK_IN.value, now - timedelta(hours=7, minutes=55), place_label),
            (ActivityType.CHECK_OUT.value, now - timedelta(hours=1), place_label),
            (ActivityType.LOGOUT.value, now - timedelta(minutes=30), place_label),
        ]
        for activity_type, occurred_at, place in activities:
            db.add(
                UserActivity(
                    user_id=executive_id,
                    activity_type=activity_type,
                    place_name=place,
                    occurred_at=occurred_at,
                )
            )
        executive.last_login = now - timedelta(hours=8)
        executive.last_logout = now - timedelta(minutes=30)

    if not db.query(CheckIn).filter(CheckIn.executive_id == executive_id).first():
        db.add(
            CheckIn(
                executive_id=executive_id,
                checkin_time=now - timedelta(hours=7, minutes=55),
                checkout_time=now - timedelta(hours=1),
                latitude=28.5355,
                longitude=77.3910,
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
