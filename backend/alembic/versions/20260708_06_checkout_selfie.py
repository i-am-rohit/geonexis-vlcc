"""add checkout selfie path

Revision ID: 20260708_06
Revises: 20260708_05
Create Date: 2026-07-08 18:15:00.000000
"""

from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op

revision: str = "20260708_06"
down_revision: Union[str, None] = "20260708_05"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column("checkins", sa.Column("checkout_selfie_path", sa.String(length=512), nullable=True))


def downgrade() -> None:
    op.drop_column("checkins", "checkout_selfie_path")
