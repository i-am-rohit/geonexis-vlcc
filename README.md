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
| **Backend** | FastAPI, SQLAlchemy, PostgreSQL, JWT, WebSockets, Alembic, Pydantic |
| **AI** | Ollama, Faster Whisper, InsightFace, Translation Service |

---

## System Architecture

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

### Pattern: MVVM + Coordinator + Dependency Injection

```
ios/
├── GeonexisVLCCApp.swift          # App entry point
├── Application/
│   ├── AppContainer.swift         # DI container — injects all services
│   ├── AppCoordinatorView.swift   # Root navigation coordinator
│   └── AppRoute.swift             # Typed route enum
├── DesignSystem/
│   └── AppTheme.swift             # Colors, typography, spacing tokens
├── Components/
│   ├── PrimaryButton.swift        # Reusable button
│   └── RoundedCard.swift          # Reusable card container
├── Models/
│   └── UserModels.swift           # Domain models (UserProfile, UserRole)
├── ViewModels/
│   ├── AuthViewModels.swift       # LoginViewModel
│   └── MeetingViewModel.swift     # Live STT + meeting state
├── Services/
│   ├── ServiceProtocols.swift     # Protocol contracts
│   ├── DefaultServices.swift      # Default implementations
│   ├── AI/ExecutiveAIService.swift
│   ├── Speech/SpeechRecognitionService.swift
│   └── Translation/TranslationService.swift
├── Networking/
│   └── APIClient.swift            # URLSession async wrapper
├── Screens/
│   ├── FeatureScreens.swift       # All role-based screen placeholders
│   ├── Authentication/
│   ├── Meeting/
│   ├── Dashboard/
│   └── Reports/
└── Utilities/
    └── Logger.swift
```

### Navigation Flow

`AppCoordinatorView` owns a `NavigationStack` driven by `AppRouter`. Routes are typed via `AppRoute` enum and resolved in `navigationDestination`. Post-login routing is role-based:

- Executive → `executiveHome`
- Manager → `managerDashboard`
- Super Admin → `superAdminDashboard`

### Dependency Injection

`AppContainer` is an `ObservableObject` injected at the app root via `.environmentObject()`. All services are protocol-backed and swappable for testing:

```swift
AppContainer
├── authService: AuthServiceProtocol
├── meetingService: MeetingServiceProtocol
├── aiService: AIServiceProtocol
└── locationService: LocationServiceProtocol
```

---

## Backend Architecture

### Layered Design

```
backend/
├── app/
│   ├── main.py                    # FastAPI app + health check
│   ├── core/
│   │   ├── config.py              # Settings (DB URL, JWT secret)
│   │   └── dependencies.py        # FastAPI DI providers
│   ├── api/v1/
│   │   ├── router.py              # Aggregates all v1 routes
│   │   └── routes/
│   │       ├── auth.py            # POST /auth/login
│   │       ├── meetings.py        # Meeting CRUD + WebSocket stream
│   │       └── manager.py         # Dashboard + transcripts (RBAC gated)
│   ├── auth/
│   │   ├── jwt.py                 # Token creation / validation
│   │   └── dependencies.py        # get_current_user, RBAC guards
│   ├── db/
│   │   └── session.py             # Engine, SessionLocal, Base
│   ├── models/
│   │   └── entities.py            # All SQLAlchemy ORM models
│   ├── schemas/
│   │   └── auth.py                # Pydantic request/response schemas
│   └── services/
│       ├── ai_pipeline.py         # Orchestrates STT → translate → summarize
│       ├── meeting_service.py     # Meeting lifecycle domain logic
│       ├── speech/faster_whisper_service.py
│       ├── translation/translation_service.py
│       ├── security/face_auth_service.py
│       ├── reports/report_service.py
│       └── websocket/connection_manager.py
├── alembic/                       # Database migrations
└── requirements.txt
```

### API Endpoints (v1)

| Method | Path | Access | Description |
|--------|------|--------|-------------|
| `GET` | `/health` | Public | Health check |
| `POST` | `/api/v1/auth/login` | Public | JWT login |
| `POST` | `/api/v1/meetings/start` | Executive | Start meeting session |
| `POST` | `/api/v1/meetings/stop` | Executive | End meeting, trigger summary |
| `WS` | `/api/v1/meetings/stream` | Executive | Live speech-to-text stream |
| `GET` | `/api/v1/manager/dashboard` | Manager, Super Admin | Analytics aggregates |
| `GET` | `/api/v1/manager/transcripts` | Manager, Super Admin | Transcript list |

### Dependency Injection (Backend)

FastAPI `Depends()` wires services per request:

```python
get_db()              → SQLAlchemy Session
get_ai_pipeline()     → AIPipelineService
get_meeting_service() → MeetingDomainService(db)
```

---

## Database Models

| Model | Table | Key Fields |
|-------|-------|-----------|
| `Users` | `users` | id, full_name, email, password_hash, role, is_active |
| `Customers` | `customers` | id, name, contact_number, address |
| `Meetings` | `meetings` | id, executive_id, customer_id, started_at, ended_at, language_detected |
| `CheckIns` | `check_ins` | id, executive_id, check_in_at, check_out_at, latitude, longitude |
| `Transcript` | `transcript` | id, meeting_id, content, translated_content |
| `Summary` | `summary` | id, meeting_id, summary_text, mom, action_items, sentiment, follow_up_suggestions |
| `Notifications` | `notifications` | id, user_id, title, body, is_read |
| `Settings` | `settings` | id, user_id, key, value |

### Relationships

```
Users ──< Meetings >── Customers
Meetings ── Transcript (1:1)
Meetings ── Summary (1:1)
Users ──< CheckIns
Users ──< Notifications
Users ──< Settings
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
