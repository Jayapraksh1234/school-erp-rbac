from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session, joinedload

from app.core.deps import require_roles
from app.core.security import hash_password
from app.db.session import get_db
from app.models import Classroom, Enrollment, Role, RoleName, User
from app.schemas.academic import (
    AdminStatsOut,
    ClassroomCreateRequest,
    ClassroomOut,
    EnrollmentCreateRequest,
)
from app.schemas.common import MessageResponse
from app.schemas.user import UserCreateRequest, UserOut, UserStatusUpdateRequest

router = APIRouter(
    prefix="/admin",
    tags=["Admin"],
    dependencies=[Depends(require_roles(RoleName.ADMIN))],
)


def _user_out(user: User) -> UserOut:
    return UserOut(
        id=user.id,
        email=user.email,
        full_name=user.full_name,
        role=user.role.name.value,
        is_active=user.is_active,
        created_at=user.created_at,
    )


def _classroom_out(classroom: Classroom) -> ClassroomOut:
    return ClassroomOut(
        id=classroom.id,
        name=classroom.name,
        subject=classroom.subject,
        academic_year=classroom.academic_year,
        teacher_id=classroom.teacher_id,
        teacher_name=classroom.teacher.full_name if classroom.teacher else "Unassigned",
        student_count=len(classroom.enrollments),
    )


@router.get("/stats", response_model=AdminStatsOut)
def get_system_stats(db: Session = Depends(get_db)) -> AdminStatsOut:
    users = db.query(User).options(joinedload(User.role)).all()
    total_classrooms = db.query(Classroom).count()
    return AdminStatsOut(
        total_users=len(users),
        total_admins=sum(1 for u in users if u.role.name == RoleName.ADMIN),
        total_teachers=sum(1 for u in users if u.role.name == RoleName.TEACHER),
        total_students=sum(1 for u in users if u.role.name == RoleName.STUDENT),
        total_classrooms=total_classrooms,
        active_users=sum(1 for u in users if u.is_active),
    )


@router.get("/users", response_model=list[UserOut])
def list_users(
    role: RoleName | None = Query(default=None),
    db: Session = Depends(get_db),
) -> list[UserOut]:
    query = db.query(User).options(joinedload(User.role)).order_by(User.id.asc())
    if role is not None:
        query = query.join(Role).filter(Role.name == role)
    return [_user_out(u) for u in query.all()]


@router.post("/users", response_model=UserOut, status_code=status.HTTP_201_CREATED)
def create_user(payload: UserCreateRequest, db: Session = Depends(get_db)) -> UserOut:
    role = db.query(Role).filter(Role.name == payload.role).first()
    if role is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Role '{payload.role.value}' is not configured.",
        )

    user = User(
        email=payload.email.lower().strip(),
        full_name=payload.full_name.strip(),
        hashed_password=hash_password(payload.password),
        role_id=role.id,
        is_active=True,
    )
    db.add(user)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="A user with this email already exists.",
        )
    db.refresh(user)
    user = db.query(User).options(joinedload(User.role)).filter(User.id == user.id).one()
    return _user_out(user)


@router.patch("/users/{user_id}/status", response_model=UserOut)
def update_user_status(
    user_id: int,
    payload: UserStatusUpdateRequest,
    db: Session = Depends(get_db),
    current_admin: User = Depends(require_roles(RoleName.ADMIN)),
) -> UserOut:
    if user_id == current_admin.id and not payload.is_active:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Administrators cannot deactivate their own account.",
        )
    user = db.query(User).options(joinedload(User.role)).filter(User.id == user_id).first()
    if user is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")

    user.is_active = payload.is_active
    db.commit()
    db.refresh(user)
    return _user_out(user)


@router.get("/classrooms", response_model=list[ClassroomOut])
def list_classrooms(db: Session = Depends(get_db)) -> list[ClassroomOut]:
    classrooms = (
        db.query(Classroom)
        .options(joinedload(Classroom.teacher), joinedload(Classroom.enrollments))
        .order_by(Classroom.id.asc())
        .all()
    )
    return [_classroom_out(c) for c in classrooms]


@router.post("/classrooms", response_model=ClassroomOut, status_code=status.HTTP_201_CREATED)
def create_classroom(payload: ClassroomCreateRequest, db: Session = Depends(get_db)) -> ClassroomOut:
    teacher = (
        db.query(User)
        .options(joinedload(User.role))
        .filter(User.id == payload.teacher_id)
        .first()
    )
    if teacher is None or teacher.role.name != RoleName.TEACHER:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Assigned teacher_id must belong to a valid teacher account.",
        )

    classroom = Classroom(
        name=payload.name.strip(),
        subject=payload.subject.strip(),
        academic_year=payload.academic_year.strip(),
        teacher_id=teacher.id,
    )
    db.add(classroom)
    db.commit()
    db.refresh(classroom)
    classroom = (
        db.query(Classroom)
        .options(joinedload(Classroom.teacher), joinedload(Classroom.enrollments))
        .filter(Classroom.id == classroom.id)
        .one()
    )
    return _classroom_out(classroom)


@router.post("/enrollments", response_model=MessageResponse, status_code=status.HTTP_201_CREATED)
def enroll_student(payload: EnrollmentCreateRequest, db: Session = Depends(get_db)) -> MessageResponse:
    student = (
        db.query(User)
        .options(joinedload(User.role))
        .filter(User.id == payload.student_id)
        .first()
    )
    if student is None or student.role.name != RoleName.STUDENT:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="student_id must belong to a valid student account.",
        )

    classroom = db.query(Classroom).filter(Classroom.id == payload.classroom_id).first()
    if classroom is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Classroom not found.")

    enrollment = Enrollment(student_id=student.id, classroom_id=classroom.id)
    db.add(enrollment)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Student is already enrolled in this classroom.",
        )
    return MessageResponse(message=f"Enrolled {student.full_name} into {classroom.name}.")
