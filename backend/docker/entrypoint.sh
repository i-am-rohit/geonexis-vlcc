#!/bin/sh
set -eu

echo "==> Waiting for PostgreSQL..."
python - <<'PY'
import os
import time

from sqlalchemy import create_engine
from sqlalchemy.exc import OperationalError

url = os.environ["DATABASE_URL"]
engine = create_engine(url, pool_pre_ping=True)

for attempt in range(1, 61):
    try:
        with engine.connect() as conn:
            conn.exec_driver_sql("SELECT 1")
        print("Database is ready.")
        break
    except OperationalError:
        if attempt == 60:
            raise
        print(f"  attempt {attempt}/60 — database not ready, retrying...")
        time.sleep(2)
PY

echo "==> Running migrations..."
alembic upgrade head

echo "==> Bootstrapping super admin (idempotent, keeps existing users)..."
python -m app.database.bootstrap

echo "==> Starting API..."
exec uvicorn app.main:app --host 0.0.0.0 --port 8000
