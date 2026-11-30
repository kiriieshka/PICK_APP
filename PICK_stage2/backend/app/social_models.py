from sqlalchemy import String, Integer, Boolean, ForeignKey, UniqueConstraint, CheckConstraint, Index, false
from sqlalchemy.orm import Mapped, mapped_column
from .db import Base

class SocialProfile(Base):
    __tablename__ = 'social_profiles'
    user_id: Mapped[str] = mapped_column(ForeignKey('users.id', ondelete='CASCADE'), primary_key=True)
    handle: Mapped[str] = mapped_column(String(30), unique=True)
    name: Mapped[str] = mapped_column(String(80))
    enabled: Mapped[bool] = mapped_column(Boolean, default=True)

class Follow(Base):
    __tablename__ = 'follows'
    source: Mapped[str] = mapped_column(ForeignKey('users.id', ondelete='CASCADE'), primary_key=True)
    target: Mapped[str] = mapped_column(ForeignKey('users.id', ondelete='CASCADE'), primary_key=True)
    accepted: Mapped[bool] = mapped_column(Boolean, default=False)
    created: Mapped[int] = mapped_column(Integer)
    __table_args__ = (CheckConstraint('source <> target'), Index('ix_follows_target', 'target', 'accepted'))

class Block(Base):
    __tablename__ = 'blocks'
    source: Mapped[str] = mapped_column(ForeignKey('users.id', ondelete='CASCADE'), primary_key=True)
    target: Mapped[str] = mapped_column(ForeignKey('users.id', ondelete='CASCADE'), primary_key=True)
    __table_args__ = (CheckConstraint('source <> target'), Index('ix_blocks_target', 'target'))

class Post(Base):
    __tablename__ = 'social_posts'
    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    author: Mapped[str] = mapped_column(ForeignKey('users.id', ondelete='CASCADE'), index=True)
    workout_id: Mapped[str] = mapped_column(ForeignKey('workouts.id', ondelete='CASCADE'))
    workout_revision: Mapped[int] = mapped_column(Integer)
    share_details: Mapped[bool] = mapped_column(Boolean, default=False, server_default=false())
    audience: Mapped[str] = mapped_column(String(10))
    created: Mapped[int] = mapped_column(Integer, index=True)
    __table_args__ = (UniqueConstraint('author', 'workout_id'), CheckConstraint("audience IN ('followers', 'public')"))
