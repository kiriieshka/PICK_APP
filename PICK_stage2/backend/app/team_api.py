"""Adult opt-in teams and remote, explicitly unverified practice battles."""
from datetime import datetime
import asyncio
from time import time_ns
import logging
from contextlib import suppress
from typing import Literal
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException
from pydantic import Field, field_validator
from sqlalchemy import select, or_, delete, update, exists
from .main import auth, own, commit
from .db import db, Session
from .models import Profile, Workout
from .schemas import Strict
from .social_api import require_social, active, blocked, target, identity_view, lock_users
from .security import uid, now, audit
from .team_models import Team, Member, Invite, Battle, BattleEntry
from .analytics_v2 import summarize
from .rating_catalog import CATALOG

router=APIRouter(prefix='/v1',tags=['Stage 2C'])
class TeamInput(Strict):
    name:str=Field(min_length=1,max_length=80)
    description:str=Field(default='',max_length=500)
    @field_validator('name')
    @classmethod
    def clean(cls,v):
        if not v.strip():raise ValueError('Empty name')
        return v.strip()
class InviteInput(Strict):
    user_id:UUID
    role:Literal['player','coach']='player'
class Decision(Strict):
    accept:bool
class Share(Strict):
    share:bool
class Role(Strict):
    role:Literal['admin','coach','player']
class BattleInput(Strict):
    opponent:UUID
    drill:Literal['daily','free','mid','three']='daily'
    shot_count:int=Field(10,ge=5,le=200,strict=True)
class Entry(Strict):
    workout_id:UUID

def team_view(t,m):return dict(id=t.id,name=t.name,description=t.description,role=m.role,share=m.share)
def me(s,a):require_social(s,a[0]);return a[0].id

def visible(s,viewer,other):return active(s,other) is not None and not blocked(s,viewer,other)
def membership(s,tid,who,roles=None,lock=False):
    q=select(Team).where(Team.id==tid)
    if lock:q=q.with_for_update()
    t=s.scalar(q);m=s.get(Member,(tid,who))
    if not t or not m or not visible(s,who,t.owner):raise HTTPException(404,'Team unavailable')
    if roles and m.role not in roles:raise HTTPException(403,'Insufficient team permissions')
    return t,m

@router.get('/teams')
def teams(a=Depends(auth),s=Depends(db)):
    who=me(s,a);return [team_view(t,m) for t,m in s.execute(select(Team,Member).join(Member).where(Member.user_id==who)) if visible(s,who,t.owner)]

@router.post('/teams',status_code=201)
def create_team(body:TeamInput,a=Depends(auth),s=Depends(db)):
    who=me(s,a);t=Team(id=uid(),owner=who,name=body.name,description=body.description);s.add(t);s.flush();m=Member(team_id=t.id,user_id=who,role='owner',share=False);s.add(m);audit(s,who,'team_create');commit(s);return team_view(t,m)

@router.get('/teams/invites')
def invites(a=Depends(auth),s=Depends(db)):
    who=me(s,a);return [dict(team_id=t.id,name=t.name,role=i.role,sender=identity_view(active(s,i.sender))) for t,i in s.execute(select(Team,Invite).join(Invite).where(Invite.user_id==who)) if visible(s,who,t.owner) and visible(s,who,i.sender)]

@router.get('/teams/{team}')
def detail(team:UUID,a=Depends(auth),s=Depends(db)):
    who=me(s,a);t,m=membership(s,str(team),who);roster=[]
    for r in s.scalars(select(Member).where(Member.team_id==t.id)):
        if not visible(s,who,r.user_id):continue
        p=active(s,r.user_id);roster.append(dict(**identity_view(p),role=r.role,sharing=r.share))
    return team_view(t,m)|{'members':roster}

@router.put('/teams/{team}')
def edit(team:UUID,body:TeamInput,a=Depends(auth),s=Depends(db)):
    who=me(s,a);t,m=membership(s,str(team),who,('owner','admin'),True);t.name=body.name;t.description=body.description;commit(s);return team_view(t,m)

@router.post('/teams/{team}/invites',status_code=201)
def invite(team:UUID,body:InviteInput,a=Depends(auth),s=Depends(db)):
    who=me(s,a);other=str(body.user_id);lock_users(s,who,other);t,m=membership(s,str(team),who,('owner','admin'),True);target(s,who,other)
    if not visible(s,other,t.owner):raise HTTPException(404,'Player unavailable')
    if s.get(Member,(t.id,other)):raise HTTPException(409,'Already a member')
    i=s.get(Invite,(t.id,other))
    if not i:i=Invite(team_id=t.id,user_id=other,sender=who,role=body.role);s.add(i)
    else:i.sender=who;i.role=body.role
    commit(s);return {'invited':True}

@router.put('/teams/{team}/invite')
def decide(team:UUID,body:Decision,a=Depends(auth),s=Depends(db)):
    who=me(s,a);tid=str(team);t=s.scalar(select(Team).where(Team.id==tid).with_for_update());i=s.get(Invite,(tid,who))
    if not t or not i:raise HTTPException(404,'Invite unavailable')
    sender=s.get(Member,(tid,i.sender))
    if body.accept:
        if not sender or sender.role not in ('owner','admin') or not visible(s,who,t.owner) or not visible(s,who,i.sender):raise HTTPException(404,'Invite unavailable')
        if not s.get(Member,(tid,who)):s.add(Member(team_id=tid,user_id=who,role=i.role,share=False))
    s.delete(i);commit(s);return {'accepted':body.accept}

@router.put('/teams/{team}/share')
def consent(team:UUID,body:Share,a=Depends(auth),s=Depends(db)):
    who=me(s,a);t,m=membership(s,str(team),who,lock=True);m.share=body.share;audit(s,who,'team_stats_consent');commit(s);return {'share':m.share}

@router.put('/teams/{team}/members/{other}')
def role(team:UUID,other:UUID,body:Role,a=Depends(auth),s=Depends(db)):
    who=me(s,a);t,m=membership(s,str(team),who,('owner',),True);r=s.get(Member,(t.id,str(other)))
    if not r or r.role=='owner' or not visible(s,who,r.user_id):raise HTTPException(404,'Member unavailable')
    r.role=body.role;commit(s);return {'role':r.role}

@router.delete('/teams/{team}/members/{other}')
def remove_member(team:UUID,other:UUID,a=Depends(auth),s=Depends(db)):
    who=me(s,a);t,m=membership(s,str(team),who,lock=True);r=s.get(Member,(t.id,str(other)))
    if not r or r.role=='owner':raise HTTPException(404,'Member unavailable')
    if r.user_id!=who and (m.role not in ('owner','admin') or (m.role=='admin' and r.role=='admin')):raise HTTPException(403,'Insufficient permissions')
    s.execute(delete(Invite).where(Invite.team_id==t.id,Invite.sender==r.user_id));s.delete(r);commit(s);return {'removed':True}

@router.delete('/teams/{team}')
def remove_team(team:UUID,a=Depends(auth),s=Depends(db)):
    who=me(s,a);t,_=membership(s,str(team),who,('owner',),True);s.delete(t);commit(s);return {'deleted':True}

@router.get('/teams/{team}/analytics')
def analytics(team:UUID,a=Depends(auth),s=Depends(db)):
    who=me(s,a);t,_=membership(s,str(team),who,('owner','admin','coach'));out=[]
    for r in s.scalars(select(Member).where(Member.team_id==t.id,Member.share==True)):
        if not visible(s,who,r.user_id):continue
        p=s.scalar(select(Profile).where(Profile.user_id==r.user_id));rows=s.scalars(select(Workout).where(Workout.profile_id==p.id,Workout.deleted==False)).all();out.append({'player':identity_view(active(s,r.user_id)),'summary':summarize(rows)})
    return out

INVITE_SECONDS=300

def clock_ms():return time_ns()//1_000_000
_cleanup_task=None

def purge_expired(s):
    # A conditional DELETE cannot remove an invitation already accepted by another transaction.
    return s.execute(delete(Battle).where(Battle.status=='pending',Battle.created<=clock_ms()-INVITE_SECONDS*1000)).rowcount

def cleanup_once():
    with Session() as s:
        purge_expired(s);s.commit()

async def cleanup_loop():
    while True:
        try:await asyncio.to_thread(cleanup_once)
        except Exception:logging.getLogger(__name__).exception('Battle expiry cleanup failed')
        await asyncio.sleep(5)

@router.on_event('startup')
async def start_cleanup():
    global _cleanup_task
    _cleanup_task=asyncio.create_task(cleanup_loop())

@router.on_event('shutdown')
async def stop_cleanup():
    global _cleanup_task
    if _cleanup_task:
        _cleanup_task.cancel()
        with suppress(asyncio.CancelledError):await _cleanup_task
        _cleanup_task=None

def battle_access(s,bid,who,lock=False):
    q=select(Battle).where(Battle.id==bid)
    if lock:q=q.with_for_update()
    b=s.scalar(q)
    if not b or who not in (b.sender,b.opponent) or not visible(s,who,b.opponent if who==b.sender else b.sender):raise HTTPException(404,'Battle unavailable')
    if b.status in ('cancelled','declined'):raise HTTPException(404,'Battle unavailable')
    if b.status=='pending' and b.created+INVITE_SECONDS*1000<=clock_ms():
        purge_expired(s);commit(s);raise HTTPException(410,'Battle invitation expired')
    return b

def battle_view(s,b,who):
    entries=[];invalid=[]
    for e in s.scalars(select(BattleEntry).where(BattleEntry.battle_id==b.id)):
        w=s.get(Workout,e.workout_id)
        if w and not w.deleted and w.revision==e.revision and w.attempts==b.shot_count:entries.append(dict(user_id=e.user_id,made=w.made,attempts=w.attempts))
        else:invalid.append(e.user_id)
    winner=None;complete=len(entries)==2 and b.status=='accepted'
    if complete:winner='draw' if entries[0]['made']==entries[1]['made'] else max(entries,key=lambda e:e['made'])['user_id']
    return dict(id=b.id,sender=b.sender,opponent=b.opponent,other=identity_view(active(s,b.opponent if who==b.sender else b.sender)),incoming=b.opponent==who,status='completed' if complete else b.status,drill=b.drill,shot_count=b.shot_count,title=CATALOG[b.drill]['title'],entries=entries,winner=winner,verified=False,accepted=b.accepted,created=b.created,expires_at=b.created+INVITE_SECONDS*1000 if b.status=='pending' else None,server_time=clock_ms(),invalid_entries=invalid,own_workout_id=next((e.workout_id for e in s.scalars(select(BattleEntry).where(BattleEntry.battle_id==b.id,BattleEntry.user_id==who))),None))

@router.get('/battles')
def battles(a=Depends(auth),s=Depends(db)):
    who=me(s,a);purge_expired(s);commit(s)
    return [battle_view(s,b,who) for b in s.scalars(select(Battle).where(or_(Battle.sender==who,Battle.opponent==who),Battle.status.in_(['pending','accepted'])).order_by(Battle.created.desc(),Battle.id.desc())) if visible(s,who,b.opponent if b.sender==who else b.sender)]

@router.post('/battles',status_code=201)
def new_battle(body:BattleInput,a=Depends(auth),s=Depends(db)):
    who=me(s,a);other=str(body.opponent);lock_users(s,who,other);target(s,who,other);purge_expired(s);b=Battle(id=uid(),sender=who,opponent=other,drill=body.drill,shot_count=body.shot_count,status='pending',created=clock_ms());s.add(b);commit(s);return battle_view(s,b,who)

@router.put('/battles/{battle}/decision')
def battle_decision(battle:UUID,body:Decision,a=Depends(auth),s=Depends(db)):
    who=me(s,a);b=battle_access(s,str(battle),who,True)
    if b.opponent!=who or b.status!='pending':raise HTTPException(409,'Cannot decide this battle')
    t=now();condition=(Battle.id==b.id,Battle.status=='pending',Battle.created>clock_ms()-INVITE_SECONDS*1000)
    if body.accept:
        changed=s.execute(update(Battle).where(*condition).values(status='accepted',accepted=t)).rowcount
    else:changed=s.execute(delete(Battle).where(*condition)).rowcount
    if not changed:purge_expired(s);commit(s);raise HTTPException(409,'Battle invitation no longer available')
    commit(s)
    if not body.accept:return {'declined':True}
    s.refresh(b);return battle_view(s,b,who)

@router.delete('/battles/{battle}')
def cancel_battle(battle:UUID,a=Depends(auth),s=Depends(db)):
    who=me(s,a);b=battle_access(s,str(battle),who,True)
    if b.status not in ('pending','accepted') or battle_view(s,b,who)['status']=='completed':raise HTTPException(409,'Battle closed')
    if b.status=='pending' and b.sender!=who:raise HTTPException(403,'Decline the invitation instead')
    # Preserve claims for already submitted workouts to prevent reusing them in another battle.
    if s.scalar(select(exists().where(BattleEntry.battle_id==b.id))):b.status='cancelled'
    else:s.delete(b)
    commit(s);return {'cancelled':True}

@router.put('/battles/{battle}/entry')
def submit(battle:UUID,body:Entry,a=Depends(auth),s=Depends(db)):
    who=me(s,a);b=battle_access(s,str(battle),who,True);p=own(s,a[0],True);w=s.get(Workout,str(body.workout_id));ref=CATALOG[b.drill]
    if b.status!='accepted':raise HTTPException(409,'Battle not accepted')
    if not w or w.profile_id!=p.id or w.deleted:raise HTTPException(404,'Workout unavailable')
    d=w.data['drill'];started=datetime.fromisoformat(w.started.replace('Z','+00:00')).timestamp()
    if w.attempts!=b.shot_count or w.data.get('legacy') or d.get('id')!=b.drill or any(d.get(k)!=ref[k] for k in ('category','skill','difficulty','minutes','target')) or started < b.accepted or started>now()+60 or w.seconds<=0:raise HTTPException(422,f'Use a new matching catalog workout with exactly {b.shot_count} attempts after acceptance')
    e=s.get(BattleEntry,(b.id,who))
    if e:
        if e.workout_id!=w.id:raise HTTPException(409,'Entry already submitted; use the original workout')
        # A correction invalidates the old score; allow explicit re-submission of that same workout.
        e.revision=w.revision
    else:
        if s.scalar(select(BattleEntry).where(BattleEntry.workout_id==w.id)):raise HTTPException(409,'Workout already used in a battle')
        s.add(BattleEntry(battle_id=b.id,user_id=who,workout_id=w.id,revision=w.revision))
    commit(s);return battle_view(s,b,who)

def export_teams(s,who):
    return {'teams':[team_view(t,m) for t,m in s.execute(select(Team,Member).join(Member).where(Member.user_id==who))], 'received_invites':[dict(team_id=i.team_id,role=i.role,sender=i.sender) for i in s.scalars(select(Invite).where(Invite.user_id==who))], 'battles':[dict(id=b.id,sender=b.sender,opponent=b.opponent,drill=b.drill,shot_count=b.shot_count,status=b.status) for b in s.scalars(select(Battle).where(or_(Battle.sender==who,Battle.opponent==who)))], 'entries':[dict(battle_id=e.battle_id,workout_id=e.workout_id,revision=e.revision) for e in s.scalars(select(BattleEntry).where(BattleEntry.user_id==who))]}
