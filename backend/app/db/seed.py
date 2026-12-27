"""Idempotent database seed script for local development and demo deployments."""

from datetime import date, timedelta

from app.core.security import hash_password
from app.db.base import Base
from app.db.session import SessionLocal, engine
from app.models import (
    AttendanceRecord,
    AttendanceStatus,
    Classroom,
    Enrollment,
    GradeRecord,
    Role,
    RoleName,
    User,
)


def seed_database() -> None:
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        # 1. Roles
        role_map: dict[RoleName, Role] = {}
        for role_name in RoleName:
            role = db.query(Role).filter(Role.name == role_name).first()
            if role is None:
                role = Role(name=role_name)
                db.add(role)
                db.flush()
            role_map[role_name] = role

        # 2. Helper to upsert users
        def ensure_user(email: str, full_name: str, password: str, role_name: RoleName) -> User:
            existing = db.query(User).filter(User.email == email).first()
            if existing is not None:
                return existing
            user = User(
                email=email,
                full_name=full_name,
                hashed_password=hash_password(password),
                role_id=role_map[role_name].id,
                is_active=True,
            )
            db.add(user)
            db.flush()
            return user

        ensure_user("admin@schoolerp.com", "System Administrator", "Admin@123", RoleName.ADMIN)
        teacher1 = ensure_user("teacher@schoolerp.com", "Anita Sharma", "Teacher@123", RoleName.TEACHER)
        teacher2 = ensure_user("ramesh.rao@schoolerp.com", "Ramesh Rao", "Teacher@123", RoleName.TEACHER)
        student1 = ensure_user("student@schoolerp.com", "Aarav Patel", "Student@123", RoleName.STUDENT)
        student2 = ensure_user("diya.nair@schoolerp.com", "Diya Nair", "Student@123", RoleName.STUDENT)

        # 3. Classrooms
        def ensure_class(name: str, subject: str, teacher_id: int) -> Classroom:
            existing = (
                db.query(Classroom)
                .filter(Classroom.name == name, Classroom.subject == subject)
                .first()
            )
            if existing is not None:
                return existing
            cls = Classroom(
                name=name,
                subject=subject,
                academic_year="2026-2027",
                teacher_id=teacher_id,
            )
            db.add(cls)
            db.flush()
            return cls

        math_class = ensure_class("Grade 10 - A", "Mathematics", teacher1.id)
        physics_class = ensure_class("Grade 10 - A", "Physics", teacher2.id)

        # 4. Enrollments
        for student in (student1, student2):
            for cls in (math_class, physics_class):
                exists = (
                    db.query(Enrollment)
                    .filter(Enrollment.student_id == student.id, Enrollment.classroom_id == cls.id)
                    .first()
                )
                if not exists:
                    db.add(Enrollment(student_id=student.id, classroom_id=cls.id))

        db.flush()

        # 5. Sample attendance & grades (only if empty)
        if db.query(AttendanceRecord).count() == 0:
            today = date.today()
            sample_days = [
                (today - timedelta(days=3), AttendanceStatus.PRESENT),
                (today - timedelta(days=2), AttendanceStatus.PRESENT),
                (today - timedelta(days=1), AttendanceStatus.LATE),
                (today, AttendanceStatus.PRESENT),
            ]
            for d, status_val in sample_days:
                db.add(
                    AttendanceRecord(
                        student_id=student1.id,
                        classroom_id=math_class.id,
                        date=d,
                        status=status_val,
                        marked_by_id=teacher1.id,
                    )
                )

        if db.query(GradeRecord).count() == 0:
            db.add_all(
                [
                    GradeRecord(
                        student_id=student1.id,
                        classroom_id=math_class.id,
                        assessment_title="Algebra Unit Test",
                        score=88.0,
                        max_score=100.0,
                        graded_by_id=teacher1.id,
                    ),
                    GradeRecord(
                        student_id=student1.id,
                        classroom_id=physics_class.id,
                        assessment_title="Kinematics Quiz",
                        score=46.0,
                        max_score=50.0,
                        graded_by_id=teacher2.id,
                    ),
                ]
            )

        db.commit()
        print("Seed completed successfully.")
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()


if __name__ == "__main__":
    seed_database()
