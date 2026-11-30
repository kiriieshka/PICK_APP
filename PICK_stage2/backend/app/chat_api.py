"""Private text chat; membership checked on every read and write."""
from time import time_ns
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import Field, field_validator
from sqlalchemy import select, or_, func
from .main import auth, commit
from .db import db
from .schemas import Strict
from .team_api import me, membership
from .social_api import active, blocked, identity_view, lock_users
from .social_models import Block
from .chat_models import TeamMessage

router = APIRouter(prefix='/v1', tags=['Team chat'])
class MessageInput(Strict):
    client_id: UUID
    text: str = Field(min_length=1, max_length=1000)
    @field_validator('text')
    @classmethod
    def clean(cls, v):
        v = v.strip()
        if not v: raise ValueError('Empty message')
        return v

def view(s, m, who):
    p = active(s, m.author)
    return dict(id=m.id, client_id=m.client_id, author=identity_view(p) if p else None, mine=m.author==who, text=m.text, created=m.created)

@router.get('/teams/{team}/messages')
def messages(team: UUID, before: int|None=Query(None,ge=1), limit: int=Query(50,ge=1,le=100), a=Depends(auth), s=Depends(db)):
    who=me(s,a); t,_=membership(s,str(team),who)
    excluded=select(Block.target).where(Block.source==who).union(select(Block.source).where(Block.target==who))
    q=select(TeamMessage).where(TeamMessage.team_id==t.id,TeamMessage.author.not_in(excluded))
    if before is not None:q=q.where(TeamMessage.id<before)
    rows=s.scalars(q.order_by(TeamMessage.id.desc()).limit(limit+1)).all()
    more=len(rows)>limit; rows=rows[:limit]
    return {'messages':[view(s,m,who) for m in reversed(rows)],'before':rows[-1].id if more else None}

@router.post('/teams/{team}/messages',status_code=201)
def send_message(team: UUID, body: MessageInput, a=Depends(auth), s=Depends(db)):
    who=me(s,a);lock_users(s,who);t,_=membership(s,str(team),who,lock=True)
    old=s.scalar(select(TeamMessage).where(TeamMessage.author==who,TeamMessage.client_id==str(body.client_id)))
    if old:
        if old.team_id!=t.id or old.text!=body.text:raise HTTPException(409,'Message ID conflict')
        return view(s,old,who)
    created=time_ns()//1_000_000
    count=s.scalar(select(func.count()).select_from(TeamMessage).where(TeamMessage.author==who,TeamMessage.created>created-60_000))
    if count>=30:raise HTTPException(429,'Too many messages. Try again in a minute.')
    m=TeamMessage(team_id=t.id,author=who,client_id=str(body.client_id),text=body.text,created=created)
    s.add(m);commit(s);return view(s,m,who)

def export_messages(s,who):
    return [dict(team_id=m.team_id,text=m.text,created=m.created,id=m.id) for m in s.scalars(select(TeamMessage).where(TeamMessage.author==who).order_by(TeamMessage.id))]
