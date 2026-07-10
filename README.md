# Geonexis × VLCC

Enterprise scaffold for an AI-powered Field Executive Management Platform.

## Overview

Geonexis × VLCC enables field executives to check in, conduct customer meetings with live speech-to-text, and receive AI-generated summaries — while managers and super admins monitor activity, view transcripts, and access analytics in real time.

This repository contains **production-oriented architecture scaffolding** with placeholder implementations and `TODO` markers for incremental feature delivery.

---

## Tech Stack

| Layer | Technologies |
|-------|-------------|
| **iOS Client** | SwiftUI, MVVM, Combine, Async/Await, Apple Maps, AVFoundation, Vision, LocalAuthentication, URLSession, WebSocket |
| **Web Client** | React, Vite, TypeScript (Manager portal) |
| **Backend** | FastAPI, SQLAlchemy, PostgreSQL, JWT, WebSockets, Alembic, Pydantic |
| **AI** | Ollama, Faster Whisper, InsightFace, Translation Service |

---

```
┌──────────────────────┐     ┌──────────────────────┐
│  iOS App (SwiftUI)   │     │  Web Manager Portal  │
│  Executives / Mgrs   │     │  Managers / Admins   │
└──────────┬───────────┘     └──────────┬───────────┘
           │         REST /api/v1        │
           └─────────────┬───────────────┘
                         ▼
              ┌─────────────────────┐
              │  FastAPI Backend    │
              │  Auth + Manager API │
              └──────────┬──────────┘
                         ▼
              ┌─────────────────────┐
              │     PostgreSQL      │
              └─────────────────────┘
```

Both clients share **one backend**, **one user database**, and **JWT auth**:

| Client | Roles | API |
|--------|-------|-----|
| iOS app | Executive, Manager, Super Admin | `/api/v1/auth/*` |
| Web app | Manager, Super Admin | `/api/v1/auth/*`, `/api/v1/manager/*` |

### One-command dev stack

```bash
cp config/api.env.example config/api.env   # set GEONEXIS_API_HOST_LAN to your Mac IP
./scripts/sync-api-config.sh               # sync iOS + web to same backend
./scripts/start-dev.sh                     # backend :8000 + web :3000
```

| Service | URL |
|---------|-----|
| Backend API | http://127.0.0.1:8000/api/v1/health |
| Web portal | http://localhost:3000 |
| iOS Simulator | http://127.0.0.1:8000 |
| Physical iPhone | http://\<your-mac-ip\>:8000 |

Config lives in `config/api.env`. After changing your LAN IP, run `./scripts/sync-api-config.sh` again.

---

## System Architecture (detail)

```
┌─────────────────────────────────────────────────────────────────┐
│                     iOS Client (SwiftUI)                        │
│  ┌──────────┐  ┌────────────┐  ┌──────────┐  ┌───────────────┐ │
│  │ Screens  │→ │ ViewModels │→ │ Services │→ │ APIClient / WS│ │
│  └──────────┘  └────────────┘  └──────────┘  └───────┬───────┘ │
│         ↑              ↑              ↑               │         │
│    AppCoordinator   AppContainer (DI)                 │         │
└───────────────────────────────────────────────────────┼─────────┘
                                                        │ HTTPS / WSS
┌───────────────────────────────────────────────────────┼─────────┐
│                   FastAPI Backend                      │         │
│  ┌──────────┐  ┌────────────┐  ┌──────────┐  ┌───────▼───────┐ │
│  │ API v1   │→ │ Auth / RBAC│→ │ Services │→ │ SQLAlchemy ORM│ │
│  │ Routes   │  │ JWT        │  │ Layer    │  └───────┬───────┘ │
│  └──────────┘  └────────────┘  └──────────┘          │         │
│                              ┌──────────┐             │         │
│                              │ AI Layer │             │         │
│                              │ Whisper  │             │         │
│                              │ Ollama   │             │         │
│                              │ InsightF.│             │         │
│                              └──────────┘             │         │
└───────────────────────────────────────────────────────┼─────────┘
                                                        │
                                               ┌────────▼────────┐
                                               │   PostgreSQL    │
                                               └─────────────────┘
```

---

## User Roles

| Role | Capabilities |
|------|-------------|
| **Super Admin** | Full system access, user management, all manager features |
| **Manager** | Dashboard, executive monitoring, transcripts, analytics, reports, AI insights |
| **Executive** | Login, face login, GPS check-in/out, meetings, live STT, AI summary, profile |

---

## iOS Architecture

### Updated Project Layout

```
geonexis/
│
├── backend/
│
├── ios/
│   ├── GeonexisVLCC.xcodeproj
│   ├── GeonexisVLCC/
│   │   ├── GeonexisVLCCApp.swift
│   │   ├── ContentView.swift
│   │   ├── Assets.xcassets
│   │   ├── Models/
│   │   ├── ViewModels/
│   │   ├── Services/
│   │   ├── Screens/
│   │   ├── Components/
│   │   ├── Networking/
│   │   └── Utilities/
│   │
│   └── Podfile
│
└── README.md
```

### App Pattern

The iOS app follows `SwiftUI + MVVM` with modular folders:

- `Models/` for domain/state models
- `ViewModels/` for presentation and binding logic
- `Services/` for app services and API orchestration
- `Screens/` for feature UI screens
- `Components/` for reusable UI blocks
- `Networking/` for API client and transport code
- `Utilities/` for shared helpers

---

## Backend Architecture

### Layered Design

```
backend/
├── app/
│   ├── main.py                    # ASGI entrypoint
│   ├── factory.py                 # Application factory
│   ├── core/
│   │   ├── config.py              # Environment bootstrap
│   │   ├── settings.py            # Pydantic settings
│   │   ├── dependencies.py        # FastAPI DI providers
│   │   └── exception_handlers.py  # Global exception handling
│   ├── api/v1/
│   │   ├── router.py              # Aggregates all v1 routes
│   │   └── endpoints/
│   │       ├── system.py          # Health/version endpoints
│   │       ├── auth.py            # Auth endpoints (Phase 3)
│   │       └── websocket.py       # WS placeholder
│   ├── auth/
│   │   ├── jwt.py                 # JWT access/refresh token utilities
│   │   ├── password.py            # bcrypt hashing
│   │   ├── permissions.py         # RBAC role/permission map
│   │   └── dependencies.py        # current user + role guards
│   ├── database/
│   │   ├── session.py             # Engine, SessionLocal, Base, get_db
│   │   ├── init_db.py             # Database health/init helpers
│   │   └── seed.py                # Initial seed users
│   ├── middleware/
│   │   └── __init__.py            # Request/CORS/Compression middleware
│   ├── models/
│   │   ├── mixins.py              # UUID/Timestamp/SoftDelete mixins
│   │   └── entities.py            # Phase 3 domain models
│   ├── repositories/
│   │   ├── base.py                # Generic repository pattern
│   │   ├── user_repository.py
│   │   ├── customer_repository.py
│   │   └── meeting_repository.py
│   ├── schemas/
│   │   ├── base.py
│   │   └── auth.py
│   └── services/
│       ├── authentication_service.py
│       ├── user_service.py
│       ├── customer_service.py
│       └── meeting_service.py     # Placeholder for Phase 4
├── alembic/
│   ├── env.py
│   └── versions/                  # Initial Phase 3 migration
├── tests/
├── logs/
├── uploads/
├── prompts/
├── .env.example
└── requirements.txt
```

### API Endpoints (v1)

| Method | Path | Access | Description |
|--------|------|--------|-------------|
| `GET` | `/health` | Public | Health check |
| `GET` | `/api/v1/health` | Public | API health + DB status |
| `GET` | `/api/v1/version` | Public | API version info |
| `POST` | `/api/v1/auth/login` | Public | JWT login |
| `POST` | `/api/v1/auth/logout` | Authenticated | Logout placeholder |
| `POST` | `/api/v1/auth/refresh` | Public | Refresh access token |
| `POST` | `/api/v1/auth/change-password` | Authenticated | Rotate password |
| `POST` | `/api/v1/auth/face-login` | Public | Face login placeholder |
| `GET` | `/api/v1/auth/me` | Authenticated | Current user profile |
| `WS` | `/api/v1/ws/echo` | Public | WebSocket placeholder |

### Dependency Injection (Backend)

FastAPI `Depends()` wires services per request:

```python
get_db()                     → SQLAlchemy Session
get_user_repository(db)      → UserRepository
get_customer_repository(db)  → CustomerRepository
get_meeting_repository(db)   → MeetingRepository
get_authentication_service(db) → AuthenticationService
get_user_service(db)         → UserService
get_customer_service(db)     → CustomerService
get_meeting_service(db)      → MeetingService (placeholder)
```

---

## Database Models

| Model | Table | Key Fields |
|-------|-------|-----------|
| `User` | `users` | employee_id, full_name, email, password_hash, role, manager_id, is_active |
| `Customer` | `customers` | customer_code, name, contact fields, assigned_executive_id |
| `Meeting` | `meetings` | executive_id, customer_id, meeting_date, status, language |
| `Transcript` | `transcripts` | meeting_id, transcript_text, language, translated_text |
| `Summary` | `summaries` | meeting_id, summary, mom, action_items, sentiment, follow_up |
| `CheckIn` | `checkins` | executive_id, checkin_time, checkout_time, latitude, longitude |

### Relationships

```
User (manager) ──< User (team members)
User ──< Meeting >── Customer
Meeting ── Transcript (1:1)
Meeting ── Summary (1:1)
User ──< CheckIn
```

---

## AI Pipeline

```
Audio Stream (in-memory only, never persisted)
       │
       ▼
Faster Whisper ──→ Language Detection (Hindi / English / Hinglish)
       │
       ▼
Translation Service ──→ Normalized transcript text
       │
       ▼
Ollama ──→ Summary, MoM, Action Items, Sentiment, Follow-up Suggestions
       │
       ▼
PostgreSQL (transcript + summary saved; audio discarded)
```

Supported languages: **Hindi**, **English**, **Hinglish** with automatic detection.

---

## Security Model

| Concern | Implementation |
|---------|---------------|
| Authentication | JWT (HS256) with configurable secret and expiry |
| Authorization | Role-based access control via FastAPI dependencies |
| Transcript visibility | Manager and Super Admin only — executives cannot access saved transcripts |
| Audio storage | **Never persisted** — processed in-memory and discarded |
| Data persistence | Transcript text and AI summary only |
| Transport | HTTPS-ready (TLS termination at reverse proxy) |
| Face login | InsightFace embedding verification (server-side) |
| Biometrics | LocalAuthentication on device, verified against backend |

---

## Design System (iOS)

| Token | Value |
|-------|-------|
| Primary | Deep Blue `#0A337A` |
| Accent | Cyan `#00C7DB` |
| Card radius | 16pt |
| Modes | Light and Dark (system adaptive) |
| Guidelines | Apple Human Interface Guidelines |

---

## Status

| Area | State |
|------|-------|
| Folder structure | Complete |
| iOS screens (placeholders) | Complete |
| Backend models | Complete |
| Navigation architecture | Complete |
| DI architecture (iOS + backend) | Complete |
| Service placeholders | Complete |
| Reusable UI components | Complete |
| MVVM ViewModels | Complete |
| API route stubs | Complete |
| Alembic migrations | Scaffold only |
| Business logic | TODO |
| AI integrations | TODO |
| Xcode project file | TODO |

---

## Next Steps

1. Generate Alembic initial migration from `entities.py`
2. Implement auth flow (login, JWT refresh, keychain storage)
3. Wire WebSocket live STT pipeline (Faster Whisper)
4. Integrate Ollama for meeting summaries
5. Add InsightFace face verification endpoint
6. Build manager dashboard with real analytics queries
7. Create Xcode project with module grouping and environment configs
