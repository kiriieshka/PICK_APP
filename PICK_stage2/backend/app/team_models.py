from sqlalchemy import String, Integer, BigInteger, Boolean, ForeignKey, CheckConstraint, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column
from .db import Base
from time import time_ns

class Team(Base):
    __tablename__='teams'
    id: Mapped[str]=mapped_column(String(36),primary_key=True)
    owner: Mapped[str]=mapped_column(ForeignKey('users.id',ondelete='CASCADE'),index=True)
    name: Mapped[str]=mapped_column(String(80))
    description: Mapped[str]=mapped_column(String(500),default='')

class Member(Base):
    __tablename__='team_members'
    team_id: Mapped[str]=mapped_column(ForeignKey('teams.id',ondelete='CASCADE'),primary_key=True)
    user_id: Mapped[str]=mapped_column(ForeignKey('users.id',ondelete='CASCADE'),primary_key=True,index=True)
    role: Mapped[str]=mapped_column(String(10))
    share: Mapped[bool]=mapped_column(Boolean,default=False)
    __table_args__=(CheckConstraint("role IN ('owner','admin','coach','player')"),)

class Invite(Base):
    __tablename__='team_invites'
    team_id: Mapped[str]=mapped_column(ForeignKey('teams.id',ondelete='CASCADE'),primary_key=True)
    user_id: Mapped[str]=mapped_column(ForeignKey('users.id',ondelete='CASCADE'),primary_key=True,index=True)
    sender: Mapped[str]=mapped_column(ForeignKey('users.id',ondelete='CASCADE'))
    role: Mapped[str]=mapped_column(String(10))
    __table_args__=(CheckConstraint("role IN ('player','coach')"),)

class Battle(Base):
    __tablename__='battles'
    id: Mapped[str]=mapped_column(String(36),primary_key=True)
    sender: Mapped[str]=mapped_column(ForeignKey('users.id',ondelete='CASCADE'),index=True)
    opponent: Mapped[str]=mapped_column(ForeignKey('users.id',ondelete='CASCADE'),index=True)
    drill: Mapped[str]=mapped_column(String(30))
    shot_count: Mapped[int]=mapped_column(Integer,default=10,server_default='10')
    status: Mapped[str]=mapped_column(String(12),default='pending')
    created: Mapped[int]=mapped_column(BigInteger,default=lambda:time_ns()//1_000_000,index=True)
    accepted: Mapped[int|None]=mapped_column(Integer,nullable=True)
    __table_args__=(CheckConstraint('sender <> opponent'),CheckConstraint('shot_count BETWEEN 5 AND 200',name='ck_battle_shot_count'),CheckConstraint("status IN ('pending','accepted','declined','cancelled')"))

class BattleEntry(Base):
    __tablename__='battle_entries'
    battle_id: Mapped[str]=mapped_column(ForeignKey('battles.id',ondelete='CASCADE'),primary_key=True)
    user_id: Mapped[str]=mapped_column(ForeignKey('users.id',ondelete='CASCADE'),primary_key=True)
    workout_id: Mapped[str]=mapped_column(ForeignKey('workouts.id',ondelete='CASCADE'),unique=True)
    revision: Mapped[int]=mapped_column(Integer)
