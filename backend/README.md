# Geonexis × VLCC — Backend

Production-ready FastAPI foundation for the Geonexis × VLCC Field Executive Management Platform.

**Phase 2 scope:** Architecture, configuration, database layer, logging, middleware, security placeholders, and testing infrastructure. No business logic.

---

## Tech Stack

| Component | Technology |
|-----------|-----------|
| Runtime | Python 3.12 |
| Framework | FastAPI |
| ORM | SQLAlchemy 2.x |
| Database | PostgreSQL |
| Migrations | Alembic |
| Validation | Pydantic v2 |
| Server | Uvicorn |
| Logging | Structlog |
| Testing | Pytest + httpx |

---

## Quick Start

### 1. Prerequisites

- Python 3.12+
- PostgreSQL 14+

### 2. Setup

```bash
cd backend

# Create virtual environment
python3.12 -m venv .venv
source .venv/bin/activate

# Install dependencies
pip install -r requirements.txt

# Configure environment
cp .env.example .env
# Edit .env with your PostgreSQL credentials
```

### 3. Database

```bash
# Create PostgreSQL database
createdb geonexis_vlcc

# Run migrations (when available in Phase 3+)
alembic upgrade head
```

### 4. Run Server

```bash
# Development
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000

# Or
python -m uvicorn app.main:app --reload
```

### 5. Verify

| Endpoint | URL |
|----------|-----|
| Health | http://localhost:8000/health |
| API Health | http://localhost:8000/api/v1/health |
| Version | http://localhost:8000/api/v1/version |
| Docs | http://localhost:8000/docs |

### 6. Run Tests

```bash
pytest -v
```

---

## Project Structure

```
backend/
├── app/
│   ├── main.py              # ASGI entrypoint
│   ├── factory.py           # Application factory
│   ├── api/v1/              # Versioned API routes
│   ├── auth/                # Security placeholders
│   ├── core/                # Config, settings, exceptions, DI
│   ├── database/            # Engine, session, init
│   ├── middleware/          # CORS, compression, logging
│   ├── models/              # ORM mixins (domain models in Phase 3+)
│   ├── repositories/        # Repository pattern placeholders
│   ├── schemas/             # Pydantic base schemas
│   ├── services/            # Service layer placeholders
│   ├── utils/               # Logger, enums, validators
│   └── websocket/           # WebSocket manager placeholder
├── alembic/                 # Database migrations
├── tests/                   # Pytest suite
├── logs/                    # Rotating log files
├── uploads/                 # File upload directory
├── prompts/                 # AI prompt templates (Phase 4+)
├── .env.example
├── requirements.txt
├── pytest.ini
├── README.md
└── ARCHITECTURE.md
```

---

## Environments

| Environment | `APP_ENV` | Notes |
|-------------|-----------|-------|
| Development | `development` | Debug on, Swagger enabled |
| Testing | `testing` | Used by pytest |
| Production | `production` | Swagger disabled, trusted hosts enforced |

---

## Next Phases

| Phase | Module | Status |
|-------|--------|--------|
| 3 | Domain models + Alembic migrations | TODO |
| 3 | Authentication (JWT, RBAC) | TODO |
| 4 | Meetings + WebSocket STT | TODO |
| 4 | AI (Ollama, Whisper, InsightFace) | TODO |
| 5 | Reports + Analytics | TODO |

See [ARCHITECTURE.md](./ARCHITECTURE.md) for detailed design decisions.
