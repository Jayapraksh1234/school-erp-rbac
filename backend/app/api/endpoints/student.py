from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session, joinedload

from app.core.deps import require_roles
from app.db.session import get_db
from app.models import (
    AttendanceRecord,
    AttendanceStatus,
    Classroom,
    Enrollment,
    GradeRecord,
    RoleName,
    User,
)
from app.schemas.academic import (
    AttendanceOut,
    ClassroomOut,
    GradeOut,
    StudentOverviewOut,
)

router = APIRouter(
    prefix="/student",
    tags=["Student"],
)


@router.get("/overview", response_model=StudentOverviewOut)
def get_student_overview(
    db: Session = Depends(get_db),
    current_student: User = Depends(require_roles(RoleName.STUDENT)),
) -> StudentOverviewOut:
    enrollments = (
        db.query(Enrollment)
        .options(
            joinedload(Enrollment.classroom).joinedload(Classroom.teacher),
            joinedload(Enrollment.classroom).joinedload(Classroom.enrollments),
        )
        .filter(Enrollment.student_id == current_student.id)
        .all()
    )
    classes_out = [
        ClassroomOut(
            id=e.classroom.id,
            name=e.classroom.name,
            subject=e.classroom.subject,
            academic_year=e.classroom.academic_year,
            teacher_id=e.classroom.teacher_id,
            teacher_name=e.classroom.teacher.full_name,
            student_count=len(e.classroom.enrollments),
        )
        for e in enrollments
    ]

    attendance_records = (
        db.query(AttendanceRecord)
        .options(joinedload(AttendanceRecord.classroom))
        .filter(AttendanceRecord.student_id == current_student.id)
        .order_by(AttendanceRecord.date.desc())
        .all()
    )
    if attendance_records:
        present_like = sum(
            1
            for r in attendance_records
            if r.status in (AttendanceStatus.PRESENT, AttendanceStatus.LATE)
        )
        attendance_pct = round((present_like / len(attendance_records)) * 100.0, 2)
    else:
        attendance_pct = 0.0

    grade_records = (
        db.query(GradeRecord)
        .options(joinedload(GradeRecord.classroom))
        .filter(GradeRecord.student_id == current_student.id)
        .order_by(GradeRecord.created_at.desc())
        .all()
    )
    if grade_records:
        avg_grade = round(
            sum((g.score / g.max_score) * 100.0 for g in grade_records) / len(grade_records),
            2,
        )
    else:
        avg_grade = 0.0

    return StudentOverviewOut(
        profile={
            "id": current_student.id,
            "full_name": current_student.full_name,
            "email": current_student.email,
            "role": current_student.role.name.value,
        },
        enrolled_classes=classes_out,
        attendance_percentage=attendance_pct,
        average_grade_percentage=avg_grade,
        recent_attendance=[
            AttendanceOut(
                id=r.id,
                student_id=r.student_id,
                classroom_id=r.classroom_id,
                classroom_name=r.classroom.name,
                subject=r.classroom.subject,
                date=r.date,
                status=r.status,
            )
            for r in attendance_records[:15]
        ],
        recent_grades=[
            GradeOut(
                id=g.id,
                student_id=g.student_id,
                classroom_id=g.classroom_id,
                classroom_name=g.classroom.name,
                subject=g.classroom.subject,
                assessment_title=g.assessment_title,
                score=g.score,
                max_score=g.max_score,
                percentage=round((g.score / g.max_score) * 100.0, 2),
                created_at=g.created_at,
            )
            for g in grade_records[:15]
        ],
    )
