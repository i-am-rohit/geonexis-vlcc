# Geonexis × VLCC — Backend Architecture

## Overview

The backend follows **Clean Architecture** with clear separation between API, service, repository, and data layers. All future modules plug into this foundation without structural changes.

```
┌─────────────────────────────────────────────────────────┐
│                    API Layer (FastAPI)                   │
│         Routes → Schemas → Dependencies                  │
├─────────────────────────────────────────────────────────┤
│                  Middleware Layer                        │
│   CORS │ GZip │ Trusted Hosts │ Request Logging │ Auth  │
├─────────────────────────────────────────────────────────┤
│                  Service Layer                           │
│   AIService │ MeetingService │ SpeechService │ ...      │
├─────────────────────────────────────────────────────────┤
│                Repository Layer                          │
│   BaseRepository │ UserRepo │ CustomerRepo │ ...        │
├─────────────────────────────────────────────────────────┤
│                  Data Layer                              │
│   SQLAlchemy 2.x │ PostgreSQL │ Alembic                 │
└─────────────────────────────────────────────────────────┘
```

---

## Architectural Decisions

### 1. Application Factory Pattern

**Decision:** Use `create_app()` in `app/factory.py` instead of a monolithic `main.py`.

**Why:**
- Enables multiple app instances (testing, production)
- Centralizes middleware, exception handlers, and lifecycle events
- Standard enterprise FastAPI pattern

### 2. Configuration via Pydantic Settings

**Decision:** Split `config.py` (bootstrap) and `settings.py` (Pydantic model) with `.env` support.

**Why:**
- Type-safe configuration with validation
- Environment-specific overrides (dev/test/prod)
- Single `get_settings()` cached singleton

### 3. SQLAlchemy 2.x with Mixins

**Decision:** Provide `UUIDMixin`, `TimestampMixin`, `SoftDeleteMixin` only — no domain models yet.

**Why:**
- Phase 2 is foundation-only
- Mixins enforce consistent schema patterns across all future models
- Alembic is configured but no business migrations generated

### 4. Repository Pattern

**Decision:** `BaseRepository[T]` generic class + per-domain placeholder repositories.

**Why:**
- Decouples services from ORM queries
- Enables unit testing with mock repositories
- SOLID: Single Responsibility for data access

### 5. Service Layer Placeholders

**Decision:** One service class per domain concern, injected via FastAPI `Depends()`.

**Why:**
- Business logic lives in services, not routes
- Each future phase implements its service without touching API structure
- Clear boundaries for AI, speech, location, etc.

### 6. Security as Placeholders

**Decision:** JWT, password hashing, RBAC, and auth middleware exist but raise `NotImplementedError` or return 501.

**Why:**
- Security interfaces are defined early
- No accidental partial auth implementation
- Phase 3 implements against stable contracts

### 7. Structlog for Enterprise Logging

**Decision:** JSON-structured logs to console + rotating file.

**Why:**
- Machine-parseable logs for production monitoring
- Request ID correlation via middleware
- Log rotation prevents disk exhaustion

### 8. Global Exception Handlers

**Decision:** Standardized `ErrorResponse` envelope for all errors.

**Why:**
- Consistent API error format for iOS client
- Separates validation errors from application errors
- Unhandled exceptions logged and sanitized in production

### 9. WebSocket Manager Placeholder

**Decision:** `WebSocketManager` with connect/disconnect/broadcast — echo endpoint only.

**Why:**
- Live STT in Phase 4 needs a connection manager from day one
- No business logic until meeting stream module is built

### 10. Database Initialization

**Decision:** `init_database()` logs readiness but does NOT call `create_all()`.

**Why:**
- Production schema managed exclusively via Alembic migrations
- Prevents accidental schema drift

---

## Request Lifecycle

```
Client Request
     │
     ▼
AuthenticationMiddleware  (TODO: JWT extraction)
     │
     ▼
AuthorizationMiddleware   (TODO: RBAC enforcement)
     │
     ▼
RequestLoggingMiddleware  (request_id, latency)
     │
     ▼
CORS / GZip / TrustedHost
     │
     ▼
FastAPI Route Handler
     │
     ▼
Service Layer (via Depends)
     │
     ▼
Repository Layer
     │
     ▼
PostgreSQL
```

---

## Dependency Injection Map

```python
# Database
get_db() → Session

# Repositories
get_user_repository(db) → UserRepository
get_customer_repository(db) → CustomerRepository
get_meeting_repository(db) → MeetingRepository

# Services
get_meeting_service(db) → MeetingService
get_ai_service(db) → AIService
get_location_service(db) → LocationService
get_notification_service(db) → NotificationService
get_report_service(db) → ReportService
```

---

## Security Model (Planned)

| Concern | Phase 2 | Phase 3+ |
|---------|---------|----------|
| JWT auth | Placeholder | Implement |
| Password hashing | Placeholder | bcrypt via passlib |
| RBAC | Permission map defined | Enforce in middleware |
| Transcript access | N/A | Manager + Super Admin only |
| Audio storage | N/A | Never persisted |

---

## Module Roadmap

```
Phase 2 (current)  → Foundation
Phase 3            → Models, Migrations, Authentication
Phase 4            → Meetings, GPS, WebSocket STT
Phase 5            → Ollama AI, InsightFace, Reports
```

Each phase adds implementations behind existing interfaces — no architectural rewrites required.
