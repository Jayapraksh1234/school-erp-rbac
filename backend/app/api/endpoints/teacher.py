from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session, joinedload

from app.core.deps import require_roles
from app.db.session import get_db
from app.models import (
    AttendanceRecord,
    Classroom,
    Enrollment,
    GradeRecord,
    RoleName,
    User,
)
from app.schemas.academic import (
    AttendanceMarkRequest,
    AttendanceOut,
    ClassroomOut,
    GradeCreateRequest,
    GradeOut,
    StudentRosterItem,
)

router = APIRouter(
    prefix="/teacher",
    tags=["Teacher"],
)


def _ensure_teacher_owns_class(db: Session, teacher: User, classroom_id: int) -> Classroom:
    classroom = db.query(Classroom).filter(Classroom.id == classroom_id).first()
    if classroom is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Classroom not found.")
    if classroom.teacher_id != teacher.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="You are not assigned to this classroom.",
        )
    return classroom


def _ensure_student_enrolled(db: Session, student_id: int, classroom_id: int) -> None:
    enrolled = (
        db.query(Enrollment)
        .filter(
            Enrollment.student_id == student_id,
            Enrollment.classroom_id == classroom_id,
        )
        .first()
    )
    if enrolled is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Student is not enrolled in this classroom.",
        )


@router.get("/classrooms", response_model=list[ClassroomOut])
def get_my_classrooms(
    db: Session = Depends(get_db),
    current_teacher: User = Depends(require_roles(RoleName.TEACHER)),
) -> list[ClassroomOut]:
    classrooms = (
        db.query(Classroom)
        .options(joinedload(Classroom.teacher), joinedload(Classroom.enrollments))
        .filter(Classroom.teacher_id == current_teacher.id)
        .order_by(Classroom.id.asc())
        .all()
    )
    return [
        ClassroomOut(
            id=c.id,
            name=c.name,
            subject=c.subject,
            academic_year=c.academic_year,
            teacher_id=c.teacher_id,
            teacher_name=c.teacher.full_name,
            student_count=len(c.enrollments),
        )
        for c in classrooms
    ]


@router.get("/classrooms/{classroom_id}/students", response_model=list[StudentRosterItem])
def get_classroom_students(
    classroom_id: int,
    db: Session = Depends(get_db),
    current_teacher: User = Depends(require_roles(RoleName.TEACHER)),
) -> list[StudentRosterItem]:
    _ensure_teacher_owns_class(db, current_teacher, classroom_id)
    enrollments = (
        db.query(Enrollment)
        .options(joinedload(Enrollment.student))
        .filter(Enrollment.classroom_id == classroom_id)
        .all()
    )
    return [
        StudentRosterItem(
            id=e.student.id,
            full_name=e.student.full_name,
            email=e.student.email,
        )
        for e in enrollments
    ]


@router.post("/attendance", response_model=AttendanceOut, status_code=status.HTTP_201_CREATED)
def mark_attendance(
    payload: AttendanceMarkRequest,
    db: Session = Depends(get_db),
    current_teacher: User = Depends(require_roles(RoleName.TEACHER)),
) -> AttendanceOut:
    classroom = _ensure_teacher_owns_class(db, current_teacher, payload.classroom_id)
    _ensure_student_enrolled(db, payload.student_id, payload.classroom_id)

    record = (
        db.query(AttendanceRecord)
        .filter(
            AttendanceRecord.student_id == payload.student_id,
            AttendanceRecord.classroom_id == payload.classroom_id,
            AttendanceRecord.date == payload.date,
        )
        .first()
    )
    if record is None:
        record = AttendanceRecord(
            student_id=payload.student_id,
            classroom_id=payload.classroom_id,
            date=payload.date,
            status=payload.status,
            marked_by_id=current_teacher.id,
        )
        db.add(record)
    else:
        record.status = payload.status
        record.marked_by_id = current_teacher.id

    db.commit()
    db.refresh(record)
    return AttendanceOut(
        id=record.id,
        student_id=record.student_id,
        classroom_id=record.classroom_id,
        classroom_name=classroom.name,
        subject=classroom.subject,
        date=record.date,
        status=record.status,
    )


@router.post("/grades", response_model=GradeOut, status_code=status.HTTP_201_CREATED)
def record_grade(
    payload: GradeCreateRequest,
    db: Session = Depends(get_db),
    current_teacher: User = Depends(require_roles(RoleName.TEACHER)),
) -> GradeOut:
    classroom = _ensure_teacher_owns_class(db, current_teacher, payload.classroom_id)
    _ensure_student_enrolled(db, payload.student_id, payload.classroom_id)

    grade = GradeRecord(
        student_id=payload.student_id,
        classroom_id=payload.classroom_id,
        assessment_title=payload.assessment_title.strip(),
        score=payload.score,
        max_score=payload.max_score,
        graded_by_id=current_teacher.id,
    )
    db.add(grade)
    db.commit()
    db.refresh(grade)
    return GradeOut(
        id=grade.id,
        student_id=grade.student_id,
        classroom_id=grade.classroom_id,
        classroom_name=classroom.name,
        subject=classroom.subject,
        assessment_title=grade.assessment_title,
        score=grade.score,
        max_score=grade.max_score,
        percentage=round((grade.score / grade.max_score) * 100.0, 2),
        created_at=grade.created_at,
    )
