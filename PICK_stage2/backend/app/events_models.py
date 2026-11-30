from sqlalchemy import String, Integer, Float, LargeBinary, ForeignKey, CheckConstraint, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column
from .db import Base
class PersonalPass(Base):
    __tablename__='personal_passes'
    user_id:Mapped[str]=mapped_column(ForeignKey('users.id',ondelete='CASCADE'),primary_key=True)
    expires:Mapped[int]=mapped_column(Integer)
class TeamPass(Base):
    __tablename__='team_passes'
    team_id:Mapped[str]=mapped_column(ForeignKey('teams.id',ondelete='CASCADE'),primary_key=True)
    expires:Mapped[int]=mapped_column(Integer)
class PridurocEntry(Base):
    __tablename__='priduroc_entries'
    id:Mapped[str]=mapped_column(String(36),primary_key=True)
    category:Mapped[str]=mapped_column(String(3))
    user_id:Mapped[str|None]=mapped_column(ForeignKey('users.id',ondelete='CASCADE'),nullable=True,index=True)
    team_id:Mapped[str|None]=mapped_column(ForeignKey('teams.id',ondelete='CASCADE'),nullable=True,index=True)
    created:Mapped[int]=mapped_column(Integer)
    __table_args__=(UniqueConstraint('category','user_id'),UniqueConstraint('category','team_id'),CheckConstraint("(category IN ('1v1','3v3') AND user_id IS NOT NULL AND team_id IS NULL) OR (category='5v5' AND user_id IS NULL AND team_id IS NOT NULL)"),)
class Court(Base):
    __tablename__='courts'
    id:Mapped[str]=mapped_column(String(36),primary_key=True)
    name:Mapped[str]=mapped_column(String(100))
    address:Mapped[str]=mapped_column(String(300))
    lat:Mapped[float]=mapped_column(Float,index=True)
    lon:Mapped[float]=mapped_column(Float,index=True)
    photo:Mapped[bytes]=mapped_column(LargeBinary,deferred=True)
    __table_args__=(CheckConstraint('lat BETWEEN -90 AND 90'),CheckConstraint('lon BETWEEN -180 AND 180'))
class CourtPresence(Base):
    __tablename__='court_presence'
    user_id:Mapped[str]=mapped_column(ForeignKey('users.id',ondelete='CASCADE'),primary_key=True)
    court_id:Mapped[str]=mapped_column(ForeignKey('courts.id',ondelete='CASCADE'),index=True)
    expires:Mapped[int]=mapped_column(Integer,index=True)
