# System Architecture & RBAC Design

## 1. Layered Backend Architecture

The FastAPI backend separates responsibilities across clear layers:

1. **Core (`app/core/`)**:
   - `config.py`: Typed environment configuration using `pydantic-settings`.
   - `security.py`: Password hashing via `bcrypt` directly (avoids `passlib` incompatibility with `bcrypt>=4.1`) and stateless JWT signing/verification via `PyJWT`.
   - `deps.py`: FastAPI dependencies `get_current_user` (authenticates Bearer JWT and verifies active status) and `require_roles(*allowed_roles)` (enforces RBAC with `403 Forbidden`).

2. **Database (`app/db/`, `app/models/`)**:
   - Normalized PostgreSQL schema with SQLAlchemy 2.0 `Mapped` types.
   - `pool_pre_ping=True` and `pool_recycle=300` prevent stale TCP connections on NeonDB serverless scale-to-zero wakes.

3. **Schemas (`app/schemas/`)**:
   - Strict Pydantic v2 input validation (email format, password length, grade ranges `0..100`, attendance enum).
   - Response schemas never expose `hashed_password`.

4. **Endpoints (`app/api/endpoints/`)**:
   - `/api/v1/auth`: Login, register-disabled-for-public (admin-provisioned accounts prevent privilege escalation), `/me`.
   - `/api/v1/admin`: Admin-only system stats, user CRUD, class CRUD, enrollment management.
   - `/api/v1/teacher`: Teacher-only class views, rosters, attendance marking, grade entry — scoped to `classroom.teacher_id == current_user.id`.
   - `/api/v1/student`: Student-only profile, enrolled classes, attendance summary, grades — scoped to `student_id == current_user.id`.

## 2. Database ER Schema

```
roles (id, name [UNIQUE])
  │ 1:N
  ▼
users (id, email [UNIQUE], full_name, hashed_password, role_id [FK], is_active, created_at)
  │
  ├── 1:N (as teacher_id) ──▶ classrooms (id, name, subject, academic_year, teacher_id [FK])
  │                                │ 1:N
  │                                ▼
  ├── 1:N (as student_id) ──▶ enrollments (id, student_id [FK], classroom_id [FK], UNIQUE(student_id, classroom_id))
  │
  ├── 1:N (as student_id) ──▶ attendance_records (id, student_id [FK], classroom_id [FK], date, status, marked_by_id [FK], UNIQUE(student_id, classroom_id, date))
  │
  └── 1:N (as student_id) ──▶ grade_records (id, student_id [FK], classroom_id [FK], assessment_title, score, max_score, graded_by_id [FK], created_at)
```

## 3. Defense-in-Depth Security

1. **No self-assigned roles:** Public registration is intentionally omitted; only authenticated Admins provision new accounts and assign roles.
2. **Backend-enforced RBAC + ownership checks:** Even if a user modifies client code or hits endpoints directly with `curl`, FastAPI rejects unauthorized roles (`403`) and cross-tenant access (`403` when a teacher queries another teacher's class).
3. **Database integrity constraints:** Unique composite keys prevent duplicate enrollments and double-marked attendance on the same date; check constraints validate score ranges.
4. **Stateless JWT expiration:** Short-lived tokens (`ACCESS_TOKEN_EXPIRE_MINUTES=60`) minimize exposure; revoked/deactivated users (`is_active=False`) are blocked on the very next request because `get_current_user` checks DB state.
5. **Parameterized ORM queries:** SQLAlchemy 2.0 eliminates SQL injection risk.
6. **CORS allowlist:** Driven by `ALLOWED_ORIGINS` environment variable (no wildcard `*` with credentials).
