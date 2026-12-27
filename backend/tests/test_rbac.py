"""Automated tests verifying backend-enforced RBAC and object-level isolation."""

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.core.security import hash_password
from app.db.base import Base
from app.db.session import get_db
from app.main import app
from app.models import Classroom, Enrollment, Role, RoleName, User

TEST_ENGINE = create_engine(
    "sqlite://",
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=TEST_ENGINE)


@pytest.fixture()
def client():
    Base.metadata.create_all(bind=TEST_ENGINE)
    db = TestingSessionLocal()

    roles = {}
    for rn in RoleName:
        r = Role(name=rn)
        db.add(r)
        db.flush()
        roles[rn] = r

    admin = User(email="admin@test.com", full_name="Admin", hashed_password=hash_password("Pass@123"), role_id=roles[RoleName.ADMIN].id)
    teacher1 = User(email="t1@test.com", full_name="Teacher One", hashed_password=hash_password("Pass@123"), role_id=roles[RoleName.TEACHER].id)
    teacher2 = User(email="t2@test.com", full_name="Teacher Two", hashed_password=hash_password("Pass@123"), role_id=roles[RoleName.TEACHER].id)
    student = User(email="s1@test.com", full_name="Student One", hashed_password=hash_password("Pass@123"), role_id=roles[RoleName.STUDENT].id)
    db.add_all([admin, teacher1, teacher2, student])
    db.flush()

    cls = Classroom(name="Grade 9", subject="History", academic_year="2026-2027", teacher_id=teacher1.id)
    db.add(cls)
    db.flush()
    db.add(Enrollment(student_id=student.id, classroom_id=cls.id))
    db.commit()
    cls_id = cls.id
    db.close()

    def override_get_db():
        s = TestingSessionLocal()
        try:
            yield s
        finally:
            s.close()

    app.dependency_overrides[get_db] = override_get_db
    with TestClient(app) as tc:
        tc.class_id = cls_id  # type: ignore[attr-defined]
        yield tc
    app.dependency_overrides.clear()
    Base.metadata.drop_all(bind=TEST_ENGINE)


def _auth_header(client: TestClient, email: str, password: str = "Pass@123") -> dict[str, str]:
    resp = client.post("/api/v1/auth/login", json={"email": email, "password": password})
    assert resp.status_code == 200
    return {"Authorization": f"Bearer {resp.json()['access_token']}"}


def test_unauthenticated_access_rejected(client: TestClient):
    assert client.get("/api/v1/admin/stats").status_code == 401
    assert client.get("/api/v1/teacher/classrooms").status_code == 401
    assert client.get("/api/v1/student/overview").status_code == 401


def test_student_cannot_access_admin_or_teacher_routes(client: TestClient):
    headers = _auth_header(client, "s1@test.com")
    assert client.get("/api/v1/student/overview", headers=headers).status_code == 200
    assert client.get("/api/v1/admin/stats", headers=headers).status_code == 403
    assert client.get("/api/v1/teacher/classrooms", headers=headers).status_code == 403


def test_teacher_cannot_access_admin_or_other_teachers_class(client: TestClient):
    t1_headers = _auth_header(client, "t1@test.com")
    t2_headers = _auth_header(client, "t2@test.com")

    assert client.get("/api/v1/admin/users", headers=t1_headers).status_code == 403
    assert client.get(f"/api/v1/teacher/classrooms/{client.class_id}/students", headers=t1_headers).status_code == 200
    # Object-level ownership boundary
    assert client.get(f"/api/v1/teacher/classrooms/{client.class_id}/students", headers=t2_headers).status_code == 403


def test_admin_can_access_stats_and_create_users(client: TestClient):
    headers = _auth_header(client, "admin@test.com")
    stats = client.get("/api/v1/admin/stats", headers=headers)
    assert stats.status_code == 200
    assert stats.json()["total_users"] == 4

    created = client.post(
        "/api/v1/admin/users",
        headers=headers,
        json={
            "email": "newstudent@test.com",
            "full_name": "New Student",
            "password": "StrongPassword1!",
            "role": "student",
        },
    )
    assert created.status_code == 201
    assert created.json()["role"] == "student"
