from sqlalchemy import String, Integer, BigInteger, ForeignKey, UniqueConstraint, Index
from sqlalchemy.orm import Mapped, mapped_column
from .db import Base

class TeamMessage(Base):
    __tablename__ = 'team_messages'
    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    team_id: Mapped[str] = mapped_column(ForeignKey('teams.id', ondelete='CASCADE'))
    author: Mapped[str] = mapped_column(ForeignKey('users.id', ondelete='CASCADE'), index=True)
    client_id: Mapped[str] = mapped_column(String(36))
    text: Mapped[str] = mapped_column(String(1000))
    created: Mapped[int] = mapped_column(BigInteger)
    __table_args__ = (UniqueConstraint('author', 'client_id'), Index('ix_team_messages_team_id_id', 'team_id', 'id'), {'sqlite_autoincrement': True})
