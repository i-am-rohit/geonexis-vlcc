"""user tracking fields and activity logs

Revision ID: 20260707_02
Revises: 20260707_01
Create Date: 2026-07-07 21:00:00.000000
"""

from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "20260707_02"
down_revision: Union[str, None] = "20260707_01"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column("users", sa.Column("last_logout", sa.DateTime(timezone=True), nullable=True))
    op.add_column("users", sa.Column("work_location", sa.String(length=120), nullable=True))

    op.create_table(
        "user_activity_logs",
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("activity_type", sa.String(length=32), nullable=False),
        sa.Column("place_name", sa.String(length=120), nullable=True),
        sa.Column("latitude", sa.Numeric(precision=10, scale=7), nullable=True),
        sa.Column("longitude", sa.Numeric(precision=10, scale=7), nullable=True),
        sa.Column("occurred_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.text("now()")),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_user_activity_logs_user_id", "user_activity_logs", ["user_id"], unique=False)
    op.create_index("ix_user_activity_logs_occurred_at", "user_activity_logs", ["occurred_at"], unique=False)
    op.create_index("ix_user_activity_logs_activity_type", "user_activity_logs", ["activity_type"], unique=False)


def downgrade() -> None:
    op.drop_index("ix_user_activity_logs_activity_type", table_name="user_activity_logs")
    op.drop_index("ix_user_activity_logs_occurred_at", table_name="user_activity_logs")
    op.drop_index("ix_user_activity_logs_user_id", table_name="user_activity_logs")
    op.drop_table("user_activity_logs")
    op.drop_column("users", "work_location")
    op.drop_column("users", "last_logout")
