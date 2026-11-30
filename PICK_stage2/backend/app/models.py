from sqlalchemy import String, Integer, Boolean, ForeignKey, JSON, CheckConstraint, UniqueConstraint, Index
from sqlalchemy.orm import Mapped, mapped_column
from .db import Base

class User(Base):
    __tablename__='users'
    id: Mapped[str]=mapped_column(String(36),primary_key=True)
    email: Mapped[str]=mapped_column(String(254),unique=True)
    password_hash: Mapped[str]=mapped_column(String(255))
    verified: Mapped[bool]=mapped_column(Boolean,default=False)
    created: Mapped[int]=mapped_column(Integer)

class Profile(Base):
    __tablename__='profiles'
    id: Mapped[str]=mapped_column(String(36),primary_key=True)
    user_id: Mapped[str]=mapped_column(ForeignKey('users.id',ondelete='CASCADE'),unique=True)
    data: Mapped[dict]=mapped_column(JSON)
    revision: Mapped[int]=mapped_column(Integer,default=1)

class LoginSession(Base):
    __tablename__='sessions'
    id: Mapped[str]=mapped_column(String(36),primary_key=True)
    user_id: Mapped[str]=mapped_column(ForeignKey('users.id',ondelete='CASCADE'),index=True)
    family: Mapped[str]=mapped_column(String(36),index=True)
    access_hash: Mapped[str]=mapped_column(String(64),unique=True)
    refresh_hash: Mapped[str]=mapped_column(String(64),unique=True)
    access_until: Mapped[int]=mapped_column(Integer)
    refresh_until: Mapped[int]=mapped_column(Integer)
    revoked: Mapped[bool]=mapped_column(Boolean,default=False)
    rotated: Mapped[bool]=mapped_column(Boolean,default=False)
    created: Mapped[int]=mapped_column(Integer)

class EmailToken(Base):
    __tablename__='email_tokens'
    token_hash: Mapped[str]=mapped_column(String(64),primary_key=True)
    user_id: Mapped[str]=mapped_column(ForeignKey('users.id',ondelete='CASCADE'),index=True)
    purpose: Mapped[str]=mapped_column(String(20))
    expires: Mapped[int]=mapped_column(Integer)
    used: Mapped[bool]=mapped_column(Boolean,default=False)

class Workout(Base):
    __tablename__='workouts'
    id: Mapped[str]=mapped_column(String(36),primary_key=True)
    profile_id: Mapped[str]=mapped_column(ForeignKey('profiles.id',ondelete='CASCADE'),index=True)
    data: Mapped[dict]=mapped_column(JSON)
    revision: Mapped[int]=mapped_column(Integer,default=1)
    deleted: Mapped[bool]=mapped_column(Boolean,default=False)
    started: Mapped[str]=mapped_column(String(40))
    seconds: Mapped[int]=mapped_column(Integer)
    reps: Mapped[int]=mapped_column(Integer)
    attempts: Mapped[int]=mapped_column(Integer)
    made: Mapped[int]=mapped_column(Integer)
    best_streak: Mapped[int|None]=mapped_column(Integer,nullable=True)
    __table_args__=(CheckConstraint('made >= 0 AND attempts >= made AND seconds >= 0 AND reps >= 0'),Index('ix_workouts_profile_started','profile_id','started'))

class Shot(Base):
    __tablename__='shot_attempts'
    id: Mapped[str]=mapped_column(String(36),primary_key=True)
    workout_id: Mapped[str]=mapped_column(ForeignKey('workouts.id',ondelete='CASCADE'),index=True)
    ordinal: Mapped[int]=mapped_column(Integer)
    data: Mapped[dict]=mapped_column(JSON)
    __table_args__=(UniqueConstraint('workout_id','ordinal'),)

class Audit(Base):
    __tablename__='audit_logs'
    id: Mapped[str]=mapped_column(String(36),primary_key=True)
    user_id: Mapped[str|None]=mapped_column(ForeignKey('users.id',ondelete='SET NULL'),nullable=True,index=True)
    action: Mapped[str]=mapped_column(String(50))
    created: Mapped[int]=mapped_column(Integer)
