import enum
from sqlalchemy import Enum, Integer
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base


class RoleName(str, enum.Enum):
    ADMIN = "admin"
    TEACHER = "teacher"
    STUDENT = "student"


class Role(Base):
    __tablename__ = "roles"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    name: Mapped[RoleName] = mapped_column(
        Enum(RoleName, name="role_name_enum", values_callable=lambda e: [m.value for m in e]),
        unique=True,
        nullable=False,
        index=True,
    )

    users = relationship("User", back_populates="role")
