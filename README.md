# Geonexis × VLCC

**AI-powered Field Executive Management Platform** for VLCC.

Geonexis helps VLCC field teams run day-to-day operations with verified attendance, GPS route visibility, multilingual meeting capture, and manager dashboards. Executives use the **iOS app** in the field. Managers and super admins use the **web portal** to monitor teams, review transcripts, and generate AI insights.

---

## Table of contents

1. [Project scope](#project-scope)
2. [User roles](#user-roles)
3. [Features](#features)
4. [AI / ML models](#ai--ml-models)
5. [Tech stack](#tech-stack)
6. [Architecture](#architecture)
7. [Prerequisites](#prerequisites)
8. [Docker (recommended)](#docker-recommended)
9. [Quick start (local dev)](#quick-start-local-dev)
10. [Network setup (iPhone + Mac)](#network-setup-iphone--mac)
11. [Default accounts](#default-accounts)
12. [Key user flows](#key-user-flows)
13. [API overview](#api-overview)
14. [Environment configuration](#environment-configuration)
15. [Scripts reference](#scripts-reference)
16. [Repository layout](#repository-layout)
17. [Troubleshooting](#troubleshooting)
18. [Security notes](#security-notes)
19. [Implementation status](#implementation-status)
20. [License](#license)

---

## Project scope

### In scope (current build)

| Area | What it covers |
|------|----------------|
| **Authentication** | Email/password login, JWT access + refresh tokens, role-based access control |
| **Face verification** | Selfie enroll on first Start Work; verify on Start/End Work (not on login screen) |
| **Attendance** | GPS check-in/out, daily session limits, manager reset of login/logout |
| **Location tracking** | Periodic GPS samples while checked in; route + half-hour places for managers |
| **Meetings** | Customer meetings with chunked live transcription (Hindi + English) |
| **Manager portal** | Team directory, executive track, account CRUD, transcript + AI insights |
| **AI insights** | Ollama-generated summary, MoM, action items, sentiment from transcripts |

### Out of scope / planned

- Daily task list
- Push notifications
- Full offline sync
- Production deployment hardening (this repo targets local / POC dev)
- InsightFace / cloud face APIs (local OpenCV match is used today)

Detailed requirement tracking: [`docs/EXECUTIVE_DASHBOARD_REQUIREMENTS.md`](docs/EXECUTIVE_DASHBOARD_REQUIREMENTS.md)

---

## User roles

| Role | Client | Capabilities |
|------|--------|--------------|
| **Executive** | iOS app | Start/End Work (face + GPS), attendance history, meeting assistant, profile |
| **Manager** | Web portal | View assigned executives, track attendance/routes/meetings, create executive accounts |
| **Super Admin** | Web portal | Full account management (executives + managers), team assignment, all manager features |

Executives **cannot** access the web portal. Managers **cannot** use executive field flows on iOS.

---

## Features

### Executive — iOS app

| Feature | Description |
|---------|-------------|
| **Login** | Email + password only (no camera on login). Role resolved from backend after login. |
| **Start / End Work** | Selfie + GPS check-in/out. First Start Work **enrolls** face; later sessions **verify** against enrolled photo. |
| **GPS tracking** | Location samples every ~30 minutes while checked in. Route visible to managers. |
| **My Attendance** | Current month by default. Columns: Date, Start, End, Total (`-` when missing). Filters: last 10/20/30, previous month, custom range. |
| **Meeting Assistant** | Enter customer name, record voice, live chunked transcription, end & send transcript to manager. |
| **Profile** | View profile. Face photo set once at first Start Work (not changeable from app). |

### Manager / Super Admin — web portal

| Feature | Description |
|---------|-------------|
| **Login** | Email/password (manager & super admin only). |
| **Manage Accounts** | Create/edit/delete executives and managers (super admin). Managers can create executives only. |
| **Team assignment** | Super admin assigns executives to managers from dashboard. |
| **Executive track** | Attendance, places, GPS route, meetings for a selected date. |
| **Session controls** | Reset today’s login/logout, force close open check-in. |
| **Meeting transcripts** | View transcript, generate/refresh AI insights (Ollama), delete transcript. |

### Shared backend

- FastAPI REST API (`/api/v1`)
- PostgreSQL persistence (users, attendance, meetings, transcripts, summaries)
- JWT auth with refresh
- Bonjour discovery (`_geonexis._tcp`) for iOS LAN auto-detection
- Local speech-to-text (faster-whisper) and local LLM insights (Ollama)
- Face enroll/verify (OpenCV Haar cascade + normalized grayscale embedding)

---

## AI / ML models

| Purpose | Model / library | Default | Config keys |
|---------|-----------------|---------|-------------|
| **Speech → text** | [faster-whisper](https://github.com/SYSTRAN/faster-whisper) (OpenAI Whisper weights) | `small` | `SPEECH_PROVIDER`, `LOCAL_WHISPER_*` |
| **Meeting insights** | [Ollama](https://ollama.com) LLM | `llama3.2` | `OLLAMA_BASE_URL`, `OLLAMA_MODEL` |
| **Face match** | OpenCV `haarcascade_frontalface_default` + cosine similarity | threshold `0.60` | server-side only |
| **Cloud STT (optional)** | OpenAI Whisper API | `whisper-1` | `OPENAI_API_KEY`, `WHISPER_*` |

### Speech model notes

- **`small`** — recommended for **Hindi + English (Hinglish)**; best balance for multilingual field meetings.
- **`base`** — faster, lower accuracy for Hindi.
- **`medium`** — higher accuracy, slower on CPU.
- **`tiny`** — fastest; not recommended for Hindi.

Audio chunks are processed in memory. **Meeting audio is not stored** — only transcript text (and optional AI summary) is persisted.

### Insights model notes

- Runs locally via Ollama — no OpenAI key required for insights.
- Fallback models if `llama3.2` is missing: `llama3.2:latest`, `llama3.1:8b`, `mistral:latest`, `phi3:latest`.
- Auto-generated in background when a meeting completes; managers can refresh from web UI.

### Recommended `backend/.env` (speech + AI)

```bash
SPEECH_PROVIDER=local
LOCAL_WHISPER_MODEL=small
LOCAL_WHISPER_DEVICE=cpu
LOCAL_WHISPER_COMPUTE_TYPE=int8
LOCAL_WHISPER_AUTO_LANGUAGE=true
LOCAL_WHISPER_TASK=transcribe
LOCAL_WHISPER_BEAM_SIZE=5
LOCAL_WHISPER_VAD_FILTER=false
LOCAL_WHISPER_INITIAL_PROMPT=Conversation in Hindi and English.

OLLAMA_BASE_URL=http://127.0.0.1:11434
OLLAMA_MODEL=llama3.2
OLLAMA_TIMEOUT_SECONDS=180
```

---

## Tech stack

| Layer | Technologies |
|-------|--------------|
| **iOS** | SwiftUI, MVVM, AVFoundation (camera/mic), CoreLocation, URLSession, Bonjour discovery |
| **Web** | React 19, TypeScript, Vite 7 |
| **Backend** | Python 3.12, FastAPI, SQLAlchemy 2, PostgreSQL, Alembic, Pydantic v2, JWT (python-jose), bcrypt |
| **Speech** | faster-whisper, ffmpeg |
| **Insights** | Ollama HTTP API |
| **Face** | OpenCV (opencv-python-headless), NumPy |
| **Discovery** | zeroconf (Bonjour on backend) |

---

## Architecture

```
┌────────────────────────┐       ┌────────────────────────┐
│   iOS App (SwiftUI)    │       │  Web Manager Portal    │
│   Field executives     │       │  Managers / Super Admin│
└───────────┬────────────┘       └───────────┬────────────┘
            │         REST /api/v1           │
            └──────────────┬───────────────────┘
                           ▼
                ┌──────────────────────┐
                │   FastAPI Backend    │
                │  Auth · Attendance   │
                │  Meetings · Manager  │
                │  Speech · AI · Face  │
                └──────────┬───────────┘
                           ▼
                ┌──────────────────────┐
                │     PostgreSQL       │
                └──────────────────────┘

External (local):
  faster-whisper  ← meeting audio chunks
  Ollama          ← transcript insights
```

---

## Prerequisites

| Tool | Version / notes |
|------|-----------------|
| **macOS** | Required for iOS development and local stack |
| **Python** | 3.12 + venv |
| **PostgreSQL** | Local database `geonexis_vlcc` |
| **Node.js** | 18+ (web portal) |
| **Xcode** | 15+ (iOS app) |
| **ffmpeg** | `brew install ffmpeg` (required for Whisper) |
| **Ollama** | Optional but required for AI insights (`ollama pull llama3.2`) |
| **Physical iPhone** | Required for camera face verification and meeting recording |
| **Docker** | 24+ (optional — runs full stack with one command) |

---

## Docker (recommended)

Run the **entire stack** (PostgreSQL, API, web portal, Ollama) with Docker:

```bash
# From repo root
cp docker-compose.env.example .env   # first time only
make up
# or: ./scripts/docker-up.sh
# or: docker compose up -d --build
```

| Service | URL |
|---------|-----|
| Web portal | http://localhost:3000 |
| API | http://127.0.0.1:8000 |
| API docs | http://127.0.0.1:8000/docs |
| Ollama | http://127.0.0.1:11434 |

**Login:** `admin@geonexis.local` / `Admin@123`

### Docker services

| Container | Purpose |
|-----------|---------|
| `db` | PostgreSQL 16 |
| `api` | FastAPI backend (migrations + seed on startup) |
| `web` | React app (nginx + API proxy) |
| `ollama` | Local LLM for meeting insights |
| `ollama-init` | One-shot: pulls `llama3.2` model |

### Common Docker commands

```bash
make up            # build + start all services
make down          # stop services
make logs          # tail logs
make ps            # service status
make restart       # restart stack
make seed          # re-run super admin seed
make pull-ollama   # pull/re-pull llama3.2
make shell-api     # shell into API container
make shell-db      # PostgreSQL psql shell
make clean         # stop + remove volumes (DB + models)
```

Equivalent `docker compose` commands:

```bash
docker compose up -d --build
docker compose logs -f api
docker compose exec api alembic upgrade head
docker compose exec api python -m app.database.seed
docker compose down
docker compose down -v
```

### Docker notes

- **First meeting transcription** downloads the faster-whisper `small` model into the `whisper_cache` volume (can take a few minutes).
- **First insights run** needs Ollama model — `ollama-init` pulls it automatically on `docker compose up`.
- **iOS app** still runs in Xcode on a physical iPhone; point it to `http://<Mac-LAN-IP>:8000` (published API port). Run `./scripts/sync-api-config.sh` after Docker is up.
- **Data persists** in Docker volumes: `postgres_data`, `backend_uploads`, `whisper_cache`, `ollama_data`.

### Docker files

```
docker-compose.yml
docker-compose.env.example
backend/Dockerfile
backend/docker/entrypoint.sh
web/Dockerfile
web/docker/nginx.conf
Makefile
scripts/docker-up.sh
```

---

## Quick start (local dev)

### 1. Database

```bash
createdb geonexis_vlcc
# Or in psql:
# CREATE USER geonexis WITH PASSWORD 'geonexis';
# CREATE DATABASE geonexis_vlcc OWNER geonexis;
```

### 2. Backend setup (first time)

```bash
cd backend
python3.12 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

cp .env.example .env
# Edit DATABASE_URL, JWT_SECRET_KEY, TRUSTED_HOSTS, CORS_ORIGINS

alembic upgrade head
python -m app.database.seed   # creates super admin
```

### 3. Shared API config

```bash
cp config/api.env.example config/api.env
# GEONEXIS_API_HOST_LAN = your Mac IP (see Network setup below)

./scripts/sync-api-config.sh
```

This syncs LAN IP into:
- `ios/Networking/APIEndpoints.swift`
- `web/.env.local`
- `config/api.env`

### 4. Start everything (recommended)

From repo root:

```bash
./scripts/ensure-stack.sh
```

This script:
1. Syncs API host/IP
2. Starts backend (detached, port 8000)
3. Starts web dev server (port 3000) if not running
4. Checks Ollama
5. Smoke-tests API + web login

| Service | URL |
|---------|-----|
| Backend health | http://127.0.0.1:8000/health |
| API docs (Swagger) | http://127.0.0.1:8000/docs |
| Web portal | http://localhost:3000 |
| iOS Simulator | http://127.0.0.1:8000 |
| Physical iPhone | http://\<Mac-LAN-IP\>:8000 |

**If services stop later**, run `./scripts/ensure-stack.sh` again.

### 5. iOS app

1. Open `ios/GeonexisVLCC.xcodeproj` in Xcode
2. Select your Team / signing
3. **Rebuild** after every `./scripts/sync-api-config.sh` (IP is baked into the app)
4. Run on a **physical iPhone** (same network as Mac)
5. Allow **Camera**, **Microphone**, **Location**, and **Local Network**

### 6. Ollama (meeting insights)

```bash
brew install ollama    # if needed
ollama serve             # or run as background service
ollama pull llama3.2
```

---

## Network setup (iPhone + Mac)

The iPhone and Mac must be on the **same network**. They do **not** share the same IP.

| Device | Typical role | Example IP |
|--------|--------------|------------|
| iPhone (hotspot host) | Mobile hotspot / Wi‑Fi | `172.20.10.1` |
| Mac (API server) | Connected to iPhone hotspot | `172.20.10.12` |

### Steps

1. Enable **Personal Hotspot** on iPhone
2. Connect Mac to that hotspot
3. Get Mac IP: `ipconfig getifaddr en0`
4. Run:
   ```bash
   ./scripts/sync-api-config.sh
   ./scripts/ensure-stack.sh
   ```
5. Rebuild iOS app in Xcode
6. On iPhone: **Settings → Geonexis → Local Network → On**

### Common mistake

The app timing out on an **old IP** (e.g. `172.16.3.72`) means the Mac changed networks. Re-run `sync-api-config.sh` and rebuild the iOS app.

---

## Default accounts

| Role | Email | Password | Notes |
|------|-------|----------|-------|
| **Super Admin** | `admin@geonexis.local` | `Admin@123` | Created by `python -m app.database.seed` |
| **Executive** | Created in web **Manage Accounts** | Set at creation | Uses iOS app |
| **Manager** | Created by super admin | Set at creation | Web portal only |

### Create accounts (web)

1. Log in as super admin at http://localhost:3000
2. Open **Manage Accounts** (user menu)
3. Click **New Account**
4. Required fields:
   - **Employee ID** — min 3 characters (e.g. `EXE010`)
   - **Password** — min 8 characters (e.g. `Test@12345`)
   - **Email** — must be unique
5. Assign executives to managers from the dashboard (super admin)

---

## Key user flows

### Executive login (iOS)

1. Enter email + password → backend returns role
2. No camera on login
3. Land on executive dashboard

### Start / End Work (iOS)

1. Tap **Start Work** → camera opens
2. **First time** → selfie enrolls profile face
3. **Later** → selfie verified against enrolled face
4. GPS check-in recorded; location tracking starts
5. **End Work** → verify face again + GPS check-out

### Meeting (iOS)

1. **Meeting Assistant** → enter customer name
2. **Start Meeting** → mic records; chunks sent to `/meetings/{id}/transcribe`
3. Live transcript updates (faster-whisper `small`, Hindi + English)
4. **End Meeting & Send** → transcript saved; insights auto-generated in background

### Manager track (web)

1. Log in → open executive from dashboard
2. Pick date → see login/logout, route, meetings
3. **View transcript** → **Insights** (Ollama) → optional **Delete transcript**
4. **Reset login/logout** for today if executive needs to re-check-in

---

## API overview

| Area | Endpoints |
|------|-----------|
| **System** | `GET /health`, `GET /api/v1/health` |
| **Auth** | `POST /auth/login`, `/refresh`, `/logout`, `/enroll-face`, `/verify-face`, `GET /auth/me` |
| **Attendance** | `POST /attendance/checkin`, `/checkout`, `/location`, `GET /attendance/today`, `/history` |
| **Meetings** | `POST /meetings`, `POST /meetings/{id}/transcribe`, `POST /meetings/{id}/complete`, `GET /meetings` |
| **Customers** | `GET/POST /customers` |
| **Manager** | `/manager/executives`, `/manager/users/{id}/track`, `/manager/meetings/{id}/transcript`, `/manager/meetings/{id}/insights`, user CRUD, session resets |

Full OpenAPI schema: http://127.0.0.1:8000/docs (when backend is running).

---

## Environment configuration

| File | Purpose |
|------|---------|
| `backend/.env` | Database, JWT, CORS, trusted hosts, Whisper, Ollama |
| `config/api.env` | Shared API port + Mac LAN IP for iOS/web sync |
| `web/.env.local` | Auto-generated by `sync-api-config.sh` (Vite proxy target) |

### Mandatory backend variables

```bash
DATABASE_URL=postgresql+psycopg2://geonexis:geonexis@localhost:5432/geonexis_vlcc
JWT_SECRET_KEY=<strong-random-secret>
TRUSTED_HOSTS=localhost,127.0.0.1,<Mac-LAN-IP>
CORS_ORIGINS=["http://localhost:3000","http://127.0.0.1:3000"]
```

Never commit real secrets. Copy from `*.example` files.

---

## Scripts reference

| Script | Purpose |
|--------|---------|
| `./scripts/ensure-stack.sh` | **Local dev** — sync IP, start API + web, check Ollama, smoke-test login |
| `./scripts/docker-up.sh` | **Docker** — build and start full compose stack |
| `./scripts/sync-api-config.sh` | Detect Mac LAN IP; update iOS + web API config |
| `./scripts/restart-backend.sh` | Restart FastAPI on port 8000 (detached process) |
| `./scripts/start-dev.sh` | Runs `ensure-stack.sh`, then tails logs (Ctrl+C safe) |
| `make up` / `make down` | Docker shortcuts (see [Docker](#docker-recommended)) |

---

## Repository layout

```
geonexis/
├── backend/                    # FastAPI + PostgreSQL
│   ├── Dockerfile              # API container image
│   ├── docker/entrypoint.sh    # migrate + seed + uvicorn
│   ├── app/
│   │   ├── api/v1/endpoints/   # auth, attendance, meetings, manager, customers
│   │   ├── services/           # speech, AI, face, attendance, meetings, manager
│   │   ├── models/             # SQLAlchemy entities
│   │   ├── schemas/            # Pydantic request/response models
│   │   └── database/           # session, seed, migrations helpers
│   ├── alembic/                # DB migrations
│   ├── requirements.txt
│   └── .env.example
├── ios/                        # SwiftUI executive app
│   ├── Screens/                # Login, dashboard, attendance, meetings
│   ├── ViewModels/
│   ├── Services/               # Auth, speech, location, face
│   ├── Networking/             # APIClient, BackendDiscovery, APIEndpoints
│   └── GeonexisVLCC.xcodeproj
├── web/                        # React manager portal
│   ├── Dockerfile              # nginx + static build
│   ├── docker/nginx.conf       # proxies /api → api:8000
│   ├── src/pages/              # Dashboard, ManageAccounts, ExecutiveTrack
│   ├── src/components/
│   └── src/api/
├── config/
│   └── api.env                 # Shared host/port (not committed if customized)
├── scripts/
│   ├── ensure-stack.sh
│   ├── docker-up.sh
│   ├── restart-backend.sh
│   ├── start-dev.sh
│   └── sync-api-config.sh
├── docker-compose.yml          # Full stack: db + api + web + ollama
├── docker-compose.env.example
├── Makefile                    # Docker shortcuts
├── docs/
│   └── EXECUTIVE_DASHBOARD_REQUIREMENTS.md
└── README.md
```

---

## Troubleshooting

| Issue | Fix |
|-------|-----|
| **Web login: Internal Server Error** | Backend is down. Run `./scripts/ensure-stack.sh` or `make up` (Docker) |
| **Cannot create account** | Employee ID ≥ 3 chars, password ≥ 8 chars, unique email. Check error in modal. |
| **iPhone timeout / old IP** | Same hotspot as Mac; run `sync-api-config.sh`; rebuild iOS app; enable Local Network |
| **Whisper / speech errors** | `pip install faster-whisper` in venv; `brew install ffmpeg`; `SPEECH_PROVIDER=local` |
| **Insights fail** | Start Ollama: `ollama serve` and `ollama pull llama3.2` |
| **Face verification fails** | Use physical iPhone, good lighting; face enrolled on first Start Work |
| **Camera on Simulator** | Not supported — use real device |
| **Disk full** | Free space (Whisper HF cache, Xcode DerivedData) |
| **Docker daemon not running** | Start Docker Desktop, then run `make up` |
| **Docker: API unhealthy on first start** | Wait 1–2 min (migrations). Check `docker compose logs -f api` |
| **Docker: insights fail** | Run `make pull-ollama` to download `llama3.2` |

---

## Security notes

- JWT HS256 with configurable secret and expiry
- Role-based access on all manager and executive endpoints
- Executive face photo stored once under `uploads/faces/{user_id}.jpg`
- Meeting **audio is not persisted**; transcript text and AI summary are
- Managers/super-admins only for transcripts, insights, and account admin
- Configure `TRUSTED_HOSTS` and `CORS_ORIGINS` before any non-local deployment
- Change `JWT_SECRET_KEY` and default admin password before production

---

## Implementation status

| Area | State |
|------|--------|
| Auth (email/password, JWT refresh) | ✅ |
| Face enroll/verify on Start/End Work | ✅ |
| Attendance + GPS tracking | ✅ |
| My Attendance (current month default) | ✅ |
| Meeting STT (faster-whisper, Hindi + English) | ✅ |
| Web manager track, accounts, insights | ✅ |
| Ollama meeting insights | ✅ |
| iOS Bonjour + LAN fallback discovery | ✅ |
| Daily tasks | ⏳ Planned |
| Push notifications | ⏳ Planned |
| Full offline sync | 🟡 Partial |

---

## License

Internal **VLCC × Geonexis** project. Not licensed for public redistribution. Configure secrets and production hosts before any non-local deployment.
