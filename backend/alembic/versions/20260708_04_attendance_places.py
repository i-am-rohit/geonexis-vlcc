"""add checkin place fields

Revision ID: 20260708_04
Revises: 20260707_03
Create Date: 2026-07-08 13:20:00.000000
"""

from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op

revision: str = "20260708_04"
down_revision: Union[str, None] = "20260707_03"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column("checkins", sa.Column("checkin_place", sa.String(length=255), nullable=True))
    op.add_column("checkins", sa.Column("checkout_place", sa.String(length=255), nullable=True))


def downgrade() -> None:
    op.drop_column("checkins", "checkout_place")
    op.drop_column("checkins", "checkin_place")
