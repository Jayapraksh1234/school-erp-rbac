# School ERP System with Role-Based Access Control (RBAC)

A full-stack School ERP application demonstrating **backend-enforced Role-Based Access Control (RBAC)**, JWT authentication, normalized PostgreSQL (NeonDB-ready) schema design, FastAPI REST APIs, and a responsive Flutter Web/Mobile frontend.

---

## Architecture Overview

```
Flutter Web/Mobile (go_router + Provider)
        │  HTTPS + Bearer JWT
        ▼
FastAPI REST API (Role Guards + Object-Level Ownership Checks)
        │  SQLAlchemy 2.0 (pool_pre_ping for NeonDB)
        ▼
PostgreSQL (NeonDB Serverless)
```

### Roles & Permissions

| Capability | Admin | Teacher | Student |
|---|:---:|:---:|:---:|
| System overview stats | Yes | - | - |
| Create / activate / deactivate users | Yes | - | - |
| Create & assign classes | Yes | - | - |
| Enroll students into classes | Yes | - | - |
| View assigned classes & enrolled students | All | Own classes only | - |
| Mark attendance | All | Own classes only | - |
| Record / update grades | All | Own classes only | - |
| View personal profile, attendance & grades | - | - | Own data only |

> **Security Principle:** Frontend navigation guards improve UX, while **every authorization check is strictly enforced in FastAPI** via dependency injection (`require_roles`) and database-level ownership filtering (`classroom.teacher_id == current_user.id` / `student_id == current_user.id`).

---

## Demo Credentials (Seeded)

| Role | Email | Password |
|---|---|---|
| Admin | `admin@schoolerp.com` | `Admin@123` |
| Teacher | `teacher@schoolerp.com` | `Teacher@123` |
| Student | `student@schoolerp.com` | `Student@123` |

---

## Project Structure

```
school_erp_rbac/
├── backend/                # FastAPI + SQLAlchemy 2.0 + PyJWT + bcrypt + pytest
│   ├── app/
│   │   ├── core/           # Config, JWT/bcrypt security, RBAC dependencies
│   │   ├── db/             # Engine, session, idempotent seed script
│   │   ├── models/         # Normalized ORM models
│   │   ├── schemas/        # Pydantic v2 request/response schemas
│   │   └── api/endpoints/  # Auth, Admin, Teacher, Student routers
│   └── tests/test_rbac.py  # Automated RBAC & ownership boundary tests
├── frontend/               # Flutter 3.x responsive app (Web & Mobile)
│   └── lib/
│       ├── core/           # API config, client, token storage, theme, router
│       ├── models/         # Typed Dart models
│       ├── providers/      # Auth state management
│       ├── services/       # Auth & ERP API services
│       ├── widgets/        # Responsive shell, KPI cards, empty/error views
│       └── screens/        # Login + Admin, Teacher, Student dashboards
├── docs/
│   ├── ARCHITECTURE.md
│   ├── DEPLOYMENT.md
│   └── COVER_LETTER_TEMPLATE.md
└── docker-compose.yml
```

---

## Quick Start (Local)

### 1. Backend

```bash
cd backend
python -m venv .venv
source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env        # Update DATABASE_URL (NeonDB or local PostgreSQL)
python -m app.db.seed       # Creates tables & idempotent demo data
uvicorn app.main:app --reload --port 8000
```

Interactive OpenAPI docs: `http://localhost:8000/docs`

### 2. Run RBAC Tests

```bash
cd backend
pytest -v
```

### 3. Frontend (Flutter)

```bash
cd frontend
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000/api/v1
```

For production web build:
```bash
flutter build web --release --dart-define=API_BASE_URL=https://YOUR-RENDER-BACKEND.onrender.com/api/v1
```

---

## Documentation

- [System Architecture & RBAC Deep Dive](docs/ARCHITECTURE.md)
- [Deployment Guide (NeonDB + Render + Vercel/Netlify)](docs/DEPLOYMENT.md)
- [Cover Letter Template](docs/COVER_LETTER_TEMPLATE.md)
