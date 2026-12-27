from fastapi import APIRouter, Depends, HTTPException, status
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
    AttendanceMarkRequest,
    AttendanceOut,
    ClassroomOut,
    GradeCreateRequest,
    GradeOut,
    StudentRosterItem,
    TeacherStatsOut,
    TeacherStudentDetailOut,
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


def _ensure_student_enrolled(db: Session, student_id: int, classroom_id: int) -> Enrollment:
    enrolled = (
        db.query(Enrollment)
        .options(joinedload(Enrollment.student))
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
    return enrolled


@router.get("/stats", response_model=TeacherStatsOut)
def get_teacher_stats(
    db: Session = Depends(get_db),
    current_teacher: User = Depends(require_roles(RoleName.TEACHER)),
) -> TeacherStatsOut:
    classrooms = (
        db.query(Classroom)
        .options(joinedload(Classroom.enrollments))
        .filter(Classroom.teacher_id == current_teacher.id)
        .all()
    )
    class_ids = [c.id for c in classrooms]
    unique_student_ids = {e.student_id for c in classrooms for e in c.enrollments}

    avg_attendance = 0.0
    avg_grade = 0.0

    if class_ids:
        attendance_records = (
            db.query(AttendanceRecord)
            .filter(AttendanceRecord.classroom_id.in_(class_ids))
            .all()
        )
        if attendance_records:
            present_like = sum(
                1
                for r in attendance_records
                if r.status in (AttendanceStatus.PRESENT, AttendanceStatus.LATE)
            )
            avg_attendance = round((present_like / len(attendance_records)) * 100.0, 2)

        grade_records = (
            db.query(GradeRecord)
            .filter(GradeRecord.classroom_id.in_(class_ids))
            .all()
        )
        if grade_records:
            avg_grade = round(
                sum((g.score / g.max_score) * 100.0 for g in grade_records) / len(grade_records),
                2,
            )

    return TeacherStatsOut(
        total_classes=len(classrooms),
        total_students=len(unique_student_ids),
        average_attendance_percentage=avg_attendance,
        average_grade_percentage=avg_grade,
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

    attendance_records = (
        db.query(AttendanceRecord)
        .filter(AttendanceRecord.classroom_id == classroom_id)
        .all()
    )
    grade_records = (
        db.query(GradeRecord)
        .filter(GradeRecord.classroom_id == classroom_id)
        .all()
    )

    items: list[StudentRosterItem] = []
    for e in enrollments:
        stu_att = [r for r in attendance_records if r.student_id == e.student_id]
        present_days = sum(
            1 for r in stu_att if r.status in (AttendanceStatus.PRESENT, AttendanceStatus.LATE)
        )
        att_pct = round((present_days / len(stu_att)) * 100.0, 2) if stu_att else 0.0

        stu_grades = [g for g in grade_records if g.student_id == e.student_id]
        avg_grade = (
            round(
                sum((g.score / g.max_score) * 100.0 for g in stu_grades) / len(stu_grades),
                2,
            )
            if stu_grades
            else 0.0
        )

        items.append(
            StudentRosterItem(
                id=e.student.id,
                full_name=e.student.full_name,
                email=e.student.email,
                attendance_percentage=att_pct,
                total_attendance_days=len(stu_att),
                present_days=present_days,
                average_grade_percentage=avg_grade,
                grades_count=len(stu_grades),
            )
        )
    return items


@router.get(
    "/classrooms/{classroom_id}/students/{student_id}",
    response_model=TeacherStudentDetailOut,
)
def get_student_detail_for_teacher(
    classroom_id: int,
    student_id: int,
    db: Session = Depends(get_db),
    current_teacher: User = Depends(require_roles(RoleName.TEACHER)),
) -> TeacherStudentDetailOut:
    classroom = _ensure_teacher_owns_class(db, current_teacher, classroom_id)
    enrollment = _ensure_student_enrolled(db, student_id, classroom_id)
    student = enrollment.student

    att_records = (
        db.query(AttendanceRecord)
        .filter(
            AttendanceRecord.classroom_id == classroom_id,
            AttendanceRecord.student_id == student_id,
        )
        .order_by(AttendanceRecord.date.desc())
        .all()
    )
    present_days = sum(1 for r in att_records if r.status == AttendanceStatus.PRESENT)
    late_days = sum(1 for r in att_records if r.status == AttendanceStatus.LATE)
    absent_days = sum(1 for r in att_records if r.status == AttendanceStatus.ABSENT)
    att_pct = (
        round(((present_days + late_days) / len(att_records)) * 100.0, 2)
        if att_records
        else 0.0
    )

    grade_records = (
        db.query(GradeRecord)
        .filter(
            GradeRecord.classroom_id == classroom_id,
            GradeRecord.student_id == student_id,
        )
        .order_by(GradeRecord.created_at.desc())
        .all()
    )
    avg_grade = (
        round(
            sum((g.score / g.max_score) * 100.0 for g in grade_records) / len(grade_records),
            2,
        )
        if grade_records
        else 0.0
    )

    return TeacherStudentDetailOut(
        id=student.id,
        full_name=student.full_name,
        email=student.email,
        classroom_name=classroom.name,
        subject=classroom.subject,
        attendance_percentage=att_pct,
        total_attendance_days=len(att_records),
        present_days=present_days,
        absent_days=absent_days,
        late_days=late_days,
        average_grade_percentage=avg_grade,
        attendance_history=[
            AttendanceOut(
                id=r.id,
                student_id=r.student_id,
                classroom_id=r.classroom_id,
                classroom_name=classroom.name,
                subject=classroom.subject,
                date=r.date,
                status=r.status,
            )
            for r in att_records
        ],
        grades=[
            GradeOut(
                id=g.id,
                student_id=g.student_id,
                classroom_id=g.classroom_id,
                classroom_name=classroom.name,
                subject=classroom.subject,
                assessment_title=g.assessment_title,
                score=g.score,
                max_score=g.max_score,
                percentage=round((g.score / g.max_score) * 100.0, 2),
                created_at=g.created_at,
            )
            for g in grade_records
        ],
    )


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