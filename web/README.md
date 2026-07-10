# Geonexis Manager Web Portal

Web dashboard for managers and super admins. Uses the **same FastAPI backend** as the iOS app.

## Features

- Manager / super admin login (shared backend auth)
- Executive roster with department, designation, manager, status, last login
- Create executive accounts (managers auto-assign themselves)
- Super admin can also create manager accounts
- Delete accounts (soft delete on backend)

## Quick Start (with shared backend)

From the repo root:

```bash
./scripts/start-dev.sh
```

Or manually:

```bash
# 1. Sync config (iOS + web → same backend URL)
cp config/api.env.example config/api.env
./scripts/sync-api-config.sh

# 2. Start backend
cd backend && source .venv/bin/activate
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000

# 3. Start web (proxies /api to backend)
cd web && npm install && npm run dev
```

Open http://localhost:3000

## Default logins (same users as iOS)

| Role | Email | Password |
|------|-------|----------|
| Manager | `manager@geonexis.local` | `Manager@123` |
| Super Admin | `admin@geonexis.local` | `Admin@123` |

## API base URL

**Local dev:** Vite proxies `/api` → `http://127.0.0.1:8000` (no extra config needed).

**Production build:** set `VITE_API_BASE_URL` to your deployed API origin.

## Manager API endpoints

| Method | Path | Description |
|--------|------|-------------|
| GET | `/api/v1/manager/executives` | List executives |
| POST | `/api/v1/manager/users` | Create user |
| DELETE | `/api/v1/manager/users/{id}` | Delete user |
