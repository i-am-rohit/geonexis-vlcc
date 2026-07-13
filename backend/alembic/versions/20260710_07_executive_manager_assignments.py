"""executive manager assignments

Revision ID: 20260710_07
Revises: 20260708_06
Create Date: 2026-07-10 15:35:00.000000
"""

from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "20260710_07"
down_revision: Union[str, None] = "20260708_06"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "executive_manager_assignments",
        sa.Column("executive_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("manager_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.ForeignKeyConstraint(["executive_id"], ["users.id"]),
        sa.ForeignKeyConstraint(["manager_id"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("executive_id", "manager_id", name="uq_executive_manager_assignment"),
    )
    op.create_index(
        "ix_executive_manager_assignments_executive_id",
        "executive_manager_assignments",
        ["executive_id"],
        unique=False,
    )
    op.create_index(
        "ix_executive_manager_assignments_manager_id",
        "executive_manager_assignments",
        ["manager_id"],
        unique=False,
    )

    op.execute(
        """
        INSERT INTO executive_manager_assignments (id, executive_id, manager_id, created_at, updated_at)
        SELECT gen_random_uuid(), u.id, u.manager_id, NOW(), NOW()
        FROM users u
        JOIN users m ON m.id = u.manager_id
        WHERE u.role = 'executive'
          AND u.manager_id IS NOT NULL
          AND m.role = 'manager'
          AND u.is_deleted = FALSE
        """
    )
    op.execute(
        """
        UPDATE users
        SET manager_id = NULL
        WHERE role = 'executive'
        """
    )


def downgrade() -> None:
    op.execute(
        """
        UPDATE users AS u
        SET manager_id = a.manager_id
        FROM (
            SELECT DISTINCT ON (executive_id) executive_id, manager_id
            FROM executive_manager_assignments
            ORDER BY executive_id, created_at
        ) AS a
        WHERE u.id = a.executive_id
          AND u.role = 'executive'
        """
    )
    op.drop_index("ix_executive_manager_assignments_manager_id", table_name="executive_manager_assignments")
    op.drop_index("ix_executive_manager_assignments_executive_id", table_name="executive_manager_assignments")
    op.drop_table("executive_manager_assignments")
