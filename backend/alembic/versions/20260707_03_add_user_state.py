"""add user state field separate from work location

Revision ID: 20260707_03
Revises: 20260707_02
Create Date: 2026-07-08 11:20:00.000000
"""

from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op

revision: str = "20260707_03"
down_revision: Union[str, None] = "20260707_02"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column("users", sa.Column("state", sa.String(length=120), nullable=True))


def downgrade() -> None:
    op.drop_column("users", "state")
