from datetime import date as dt_date, datetime
from pydantic import BaseModel, Field, model_validator

from app.models.attendance_grade import AttendanceStatus


class ClassroomCreateRequest(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    subject: str = Field(min_length=2, max_length=120)
    academic_year: str = Field(default="2026-2027", min_length=4, max_length=20)
    teacher_id: int = Field(gt=0)


class ClassroomOut(BaseModel):
    id: int
    name: str
    subject: str
    academic_year: str
    teacher_id: int
    teacher_name: str
    student_count: int


class EnrollmentCreateRequest(BaseModel):
    student_id: int = Field(gt=0)
    classroom_id: int = Field(gt=0)


class StudentRosterItem(BaseModel):
    id: int
    full_name: str
    email: str
    attendance_percentage: float = 0.0
    total_attendance_days: int = 0
    present_days: int = 0
    average_grade_percentage: float = 0.0
    grades_count: int = 0


class TeacherStatsOut(BaseModel):
    total_classes: int
    total_students: int
    average_attendance_percentage: float
    average_grade_percentage: float


class AttendanceMarkRequest(BaseModel):
    student_id: int = Field(gt=0)
    classroom_id: int = Field(gt=0)
    date: dt_date
    status: AttendanceStatus


class AttendanceOut(BaseModel):
    id: int
    student_id: int
    classroom_id: int
    classroom_name: str
    subject: str
    date: dt_date
    status: AttendanceStatus


class GradeCreateRequest(BaseModel):
    student_id: int = Field(gt=0)
    classroom_id: int = Field(gt=0)
    assessment_title: str = Field(min_length=2, max_length=150)
    score: float = Field(ge=0)
    max_score: float = Field(default=100.0, gt=0)

    @model_validator(mode="after")
    def validate_score_bounds(self) -> "GradeCreateRequest":
        if self.score > self.max_score:
            raise ValueError("score cannot exceed max_score.")
        return self


class GradeOut(BaseModel):
    id: int
    student_id: int
    classroom_id: int
    classroom_name: str
    subject: str
    assessment_title: str
    score: float
    max_score: float
    percentage: float
    created_at: datetime


class TeacherStudentDetailOut(BaseModel):
    id: int
    full_name: str
    email: str
    classroom_name: str
    subject: str
    attendance_percentage: float
    total_attendance_days: int
    present_days: int
    absent_days: int
    late_days: int
    average_grade_percentage: float
    attendance_history: list[AttendanceOut]
    grades: list[GradeOut]


class AdminStatsOut(BaseModel):
    total_users: int
    total_admins: int
    total_teachers: int
    total_students: int
    total_classrooms: int
    active_users: int


class StudentOverviewOut(BaseModel):
    profile: dict
    enrolled_classes: list[ClassroomOut]
    attendance_percentage: float
    average_grade_percentage: float
    recent_attendance: list[AttendanceOut]
    recent_grades: list[GradeOut]