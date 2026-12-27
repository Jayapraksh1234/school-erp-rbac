from datetime import datetime
from pydantic import BaseModel, EmailStr, Field

from app.models.role import RoleName


class UserCreateRequest(BaseModel):
    email: EmailStr
    full_name: str = Field(min_length=2, max_length=150)
    password: str = Field(min_length=8, max_length=128)
    role: RoleName


class UserStatusUpdateRequest(BaseModel):
    is_active: bool


class UserOut(BaseModel):
    id: int
    email: EmailStr
    full_name: str
    role: str
    is_active: bool
    created_at: datetime
