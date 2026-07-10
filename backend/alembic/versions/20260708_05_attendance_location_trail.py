"""add attendance location trail

Revision ID: 20260708_05
Revises: 20260708_04
Create Date: 2026-07-08 17:55:00.000000
"""

from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "20260708_05"
down_revision: Union[str, None] = "20260708_04"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column("checkins", sa.Column("checkout_latitude", sa.Numeric(10, 7), nullable=True))
    op.add_column("checkins", sa.Column("checkout_longitude", sa.Numeric(10, 7), nullable=True))

    op.create_table(
        "attendance_location_points",
        sa.Column("id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("checkin_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("executive_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("latitude", sa.Numeric(10, 7), nullable=False),
        sa.Column("longitude", sa.Numeric(10, 7), nullable=False),
        sa.Column("place_name", sa.String(length=255), nullable=True),
        sa.Column("source", sa.String(length=32), nullable=False),
        sa.Column("recorded_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.ForeignKeyConstraint(["checkin_id"], ["checkins.id"]),
        sa.ForeignKeyConstraint(["executive_id"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_attendance_location_points_checkin_id", "attendance_location_points", ["checkin_id"])
    op.create_index("ix_attendance_location_points_executive_id", "attendance_location_points", ["executive_id"])
    op.create_index("ix_attendance_location_points_recorded_at", "attendance_location_points", ["recorded_at"])


def downgrade() -> None:
    op.drop_index("ix_attendance_location_points_recorded_at", table_name="attendance_location_points")
    op.drop_index("ix_attendance_location_points_executive_id", table_name="attendance_location_points")
    op.drop_index("ix_attendance_location_points_checkin_id", table_name="attendance_location_points")
    op.drop_table("attendance_location_points")
    op.drop_column("checkins", "checkout_longitude")
    op.drop_column("checkins", "checkout_latitude")
