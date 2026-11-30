"""Authenticated, adult-only social sandbox. Workouts remain private by default."""
from typing import Literal
from datetime import date
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import Field, field_validator
from sqlalchemy import select, delete, or_, and_
from .main import auth, own, commit
from .db import db
from .models import User, Workout, Profile
from .schemas import Strict
from .social_models import SocialProfile, Follow, Block, Post
from .security import now, uid, audit
from .analytics_v2 import report

router=APIRouter(prefix='/v1',tags=['Stage 2B'])

class Identity(Strict):
    handle: str=Field(min_length=3,max_length=30,pattern=r'^[a-z0-9_]+$')
    name: str=Field(min_length=1,max_length=80)
    enabled: bool=True
    @field_validator('name')
    @classmethod
    def clean_name(cls,v):
        if not v.strip():raise ValueError('Empty name')
        return v.strip()

class Publish(Strict):
    workout_id: UUID
    audience: Literal['followers','public']='followers'
    share_details: bool=False

class Decision(Strict):
    accept: bool

def adult(s,u):
    p=own(s,u)
    if not isinstance(p.data.get('age'),int) or p.data['age']<18:
        raise HTTPException(403,'Upload your adult player profile in Account first')
    return p

def active(s,id):
    p=s.get(SocialProfile,id)
    u=s.get(User,id)
    if not p or not p.enabled or not u or not u.verified:return None
    local=s.scalar(select(Profile).where(Profile.user_id==id))
    if not local or local.data.get('age',0)<18:return None
    return p

def require_social(s,u):
    adult(s,u)
    p=active(s,u.id)
    if not p:raise HTTPException(403,'Enable your social profile first')
    return p

def blocked(s,a,b):return bool(s.get(Block,(a,b)) or s.get(Block,(b,a)))
def lock_users(s,*ids):
    # Serialize relationship writes on PostgreSQL in stable order.
    s.scalars(select(User).where(User.id.in_(sorted(set(ids)))).order_by(User.id).with_for_update()).all()

def identity_view(p):return dict(id=p.user_id,handle=p.handle,name=p.name,enabled=p.enabled)

def friends(s,a,b):
    first=s.get(Follow,(a,b));second=s.get(Follow,(b,a))
    return bool(first and first.accepted and second and second.accepted)

def relationship(s,me,other):
    if friends(s,me,other):return 'following' # legacy wire value, now mutual
    incoming=s.get(Follow,(other,me));outgoing=s.get(Follow,(me,other))
    return 'incoming' if incoming else 'pending' if outgoing else 'none'

def person(s,p,viewer):
    return identity_view(p)|{'relationship':relationship(s,viewer,p.user_id)}

def target(s,me,id):
    if id==me:raise HTTPException(422,'Choose another player')
    p=active(s,id)
    if not p or blocked(s,me,id):raise HTTPException(404,'Player unavailable')
    return p

@router.get('/analytics/detail')
def analytics_detail(a=Depends(auth),s=Depends(db)):
    p=own(s,a[0]);rows=s.scalars(select(Workout).where(Workout.profile_id==p.id,Workout.deleted==False)).all()
    return report(rows)

@router.get('/social/me')
def social_me(a=Depends(auth),s=Depends(db)):
    adult(s,a[0]);p=s.get(SocialProfile,a[0].id)
    return identity_view(p) if p else None

@router.put('/social/me')
def social_save(body:Identity,a=Depends(auth),s=Depends(db)):
    u=a[0];adult(s,u);lock_users(s,u.id);p=s.get(SocialProfile,u.id)
    if not p:p=SocialProfile(user_id=u.id);s.add(p)
    if p.handle is not None and (p.handle!=body.handle or p.name!=body.name):raise HTTPException(409,'Name and nickname are fixed for this account')
    p.handle=body.handle;p.name=body.name;p.enabled=body.enabled
    if not body.enabled:
        s.execute(delete(Follow).where(or_(Follow.source==u.id,Follow.target==u.id)))
        s.execute(delete(Post).where(Post.author==u.id))
    audit(s,u.id,'social_settings');commit(s);return identity_view(p)

@router.get('/social/players')
def players(q:str=Query('',max_length=80),a=Depends(auth),s=Depends(db)):
    me=a[0].id;require_social(s,a[0]);q=q.strip()
    if not q:return []
    excluded=select(Block.target).where(Block.source==me).union(select(Block.source).where(Block.target==me))
    rows=s.scalars(select(SocialProfile).where(SocialProfile.enabled==True,SocialProfile.user_id!=me,SocialProfile.user_id.not_in(excluded),or_(SocialProfile.handle.icontains(q,autoescape=True),SocialProfile.name.icontains(q,autoescape=True))).order_by(SocialProfile.handle).limit(50)).all()
    return [person(s,p,me) for p in rows if active(s,p.user_id)]

@router.get('/social/players/{other}')
def public_player(other:UUID,a=Depends(auth),s=Depends(db),offset:int=Query(0,ge=0,le=10000)):
    me=a[0].id;require_social(s,a[0]);id=str(other);p=target(s,me,id)
    approved=friends(s,me,id)
    q=select(Post,Workout).join(Workout,Workout.id==Post.workout_id).where(Post.author==id,Workout.deleted==False,Workout.revision==Post.workout_revision)
    if not approved:q=q.where(Post.audience=='public')
    rows=s.execute(q.order_by(Post.created.desc(),Post.id)).all()
    # Only public/authorized publications contribute; no private session or date disclosure.
    attempts=sum(w.attempts for _,w in rows);made=sum(w.made for _,w in rows)
    badges=[('First workout',len(rows)>=1),('10 workouts',len(rows)>=10),('50 workouts',len(rows)>=50),('100 shots',attempts>=100),('500 shots',attempts>=500),('1,000 shots',attempts>=1000),('100 made shots',made>=100),('500 made shots',made>=500)]
    # Streaks need detailed-stat consent and cannot be inferred from publication time.
    best=max((w.best_streak or 0 for post,w in rows if post.share_details),default=0)
    days=sorted({date.fromisoformat(w.started[:10]) for post,w in rows if post.share_details})
    run=longest=0;previous=None
    for day in days:
        run=run+1 if previous is not None and (day-previous).days==1 else 1
        longest=max(longest,run);previous=day
    badges.extend([(f'{n} days in a row',longest>=n) for n in (3,10,30)])
    badges.append(('10 in a row',best>=10))
    return dict(player=person(s,p,me),achievements=[name for name,earned in badges if earned],posts=[dict(id=post.id,author=identity_view(p),created=post.created,title=w.data['drill']['title'],seconds=w.seconds,attempts=w.attempts,made=w.made,verified=False) for post,w in rows[offset:offset+50]],more=offset+50<len(rows))

@router.put('/social/follows/{other}')
def follow(other:UUID,a=Depends(auth),s=Depends(db)):
    me=a[0].id;id=str(other);lock_users(s,me,id);require_social(s,a[0]);target(s,me,id)
    state=relationship(s,me,id)
    if state=='none':
        s.add(Follow(source=me,target=id,accepted=False,created=now()));commit(s)
        state='pending'
    return {'relationship':state}

@router.delete('/social/follows/{other}')
def unfollow(other:UUID,a=Depends(auth),s=Depends(db)):
    me=a[0].id;id=str(other);lock_users(s,me,id);require_social(s,a[0]);s.execute(delete(Follow).where(or_(and_(Follow.source==me,Follow.target==id),and_(Follow.source==id,Follow.target==me))));commit(s);return {'relationship':'none'}

@router.get('/social/requests')
def requests(a=Depends(auth),s=Depends(db)):
    me=a[0].id;require_social(s,a[0]);rows=s.scalars(select(Follow).where(Follow.target==me,Follow.accepted==False).order_by(Follow.created).limit(100)).all()
    return [identity_view(p) for r in rows if (p:=active(s,r.source)) and not blocked(s,me,r.source)]

@router.put('/social/requests/{other}')
def decide(other:UUID,body:Decision,a=Depends(auth),s=Depends(db)):
    me=a[0].id;id=str(other);lock_users(s,me,id);require_social(s,a[0]);target(s,me,id);r=s.get(Follow,(id,me))
    if not r:raise HTTPException(404,'Request unavailable')
    if friends(s,me,id):
        if body.accept:return {'accepted':True}
        raise HTTPException(409,'Remove friend instead')
    reverse=s.get(Follow,(me,id))
    if body.accept:
        r.accepted=True
        if reverse:reverse.accepted=True
        else:s.add(Follow(source=me,target=id,accepted=True,created=now()))
    else:
        s.delete(r)
    commit(s);return {'accepted':body.accept}

@router.get('/social/connections')
def connections(a=Depends(auth),s=Depends(db)):
    me=a[0].id;require_social(s,a[0]);rows=s.scalars(select(Follow).where(Follow.source==me).order_by(Follow.created)).all()
    result={'following':[],'followers':[],'pending':[],'friends':[]}
    for r in rows:
        p=active(s,r.target)
        if not p or blocked(s,me,r.target):continue
        if friends(s,me,r.target):result['friends'].append(identity_view(p))
        elif not r.accepted:result['pending'].append(identity_view(p))
    result['following']=result['friends'];result['followers']=result['friends'] # legacy clients
    return result

@router.put('/social/blocks/{other}')
def block(other:UUID,a=Depends(auth),s=Depends(db)):
    me=a[0].id;id=str(other);lock_users(s,me,id);require_social(s,a[0])
    if me==id or not active(s,id):raise HTTPException(404,'Player unavailable')
    if not s.get(Block,(me,id)):s.add(Block(source=me,target=id))
    s.execute(delete(Follow).where(or_(and_(Follow.source==me,Follow.target==id),and_(Follow.source==id,Follow.target==me))));commit(s);return {'blocked':True}

@router.get('/social/blocks')
def blocks(a=Depends(auth),s=Depends(db)):
    me=a[0].id;require_social(s,a[0]);return [identity_view(p) for r in s.scalars(select(Block).where(Block.source==me).limit(100)) if (p:=s.get(SocialProfile,r.target))]

@router.delete('/social/blocks/{other}')
def unblock(other:UUID,a=Depends(auth),s=Depends(db)):
    me=a[0].id;id=str(other);lock_users(s,me,id);require_social(s,a[0]);s.execute(delete(Block).where(Block.source==me,Block.target==id));commit(s);return {'blocked':False}

@router.post('/social/posts',status_code=201)
def publish(body:Publish,a=Depends(auth),s=Depends(db)):
    u=a[0];lock_users(s,u.id);require_social(s,u);p=own(s,u,True);w=s.get(Workout,str(body.workout_id))
    if not w or w.profile_id!=p.id or w.deleted:raise HTTPException(404,'Workout unavailable')
    r=s.scalar(select(Post).where(Post.author==u.id,Post.workout_id==w.id))
    if not r:r=Post(id=uid(),author=u.id,workout_id=w.id,created=now());s.add(r)
    r.workout_revision=w.revision;r.audience=body.audience;r.share_details=body.share_details;commit(s);return {'id':r.id,'audience':r.audience}

@router.get('/social/feed')
def feed(a=Depends(auth),s=Depends(db),offset:int=Query(0,ge=0,le=10000),following_only:bool=False):
    me=a[0].id;require_social(s,a[0]);excluded=select(Block.target).where(Block.source==me).union(select(Block.source).where(Block.target==me));following=select(Follow.target).where(Follow.source==me,Follow.accepted==True,Follow.target.in_(select(Follow.source).where(Follow.target==me,Follow.accepted==True)))
    q=select(Post,Workout,SocialProfile).join(Workout,Workout.id==Post.workout_id).join(SocialProfile,SocialProfile.user_id==Post.author).where(Workout.deleted==False,Workout.revision==Post.workout_revision,SocialProfile.enabled==True,Post.author.not_in(excluded),(or_(Post.author==me,Post.author.in_(following)) if following_only else or_(Post.author==me,Post.audience=='public',Post.author.in_(following)))).order_by(Post.created.desc(),Post.id).offset(offset).limit(50)
    result=[]
    for r,w,p in s.execute(q):
        if not active(s,r.author):continue
        result.append(dict(id=r.id,author=identity_view(p),mine=r.author==me,audience=r.audience,created=r.created,title=w.data['drill']['title'],seconds=w.seconds,attempts=w.attempts,made=w.made,verified=False))
    return result

@router.get('/social/posts/{post}/detail')
def post_detail(post:UUID,a=Depends(auth),s=Depends(db)):
    me=a[0].id;require_social(s,a[0]);r=s.get(Post,str(post))
    if not r or not active(s,r.author) or blocked(s,me,r.author):raise HTTPException(404,'Post unavailable')
    w=s.get(Workout,r.workout_id)
    if not w or w.deleted or w.revision!=r.workout_revision:raise HTTPException(404,'Post unavailable')
    if r.author!=me and r.audience!='public' and not friends(s,me,r.author):raise HTTPException(404,'Post unavailable')
    permitted=r.share_details or r.author==me
    data=dict(attempts=w.attempts,made=w.made,missed=w.attempts-w.made,seconds=w.seconds,details_shared=r.share_details,details_available=permitted,verified=False)
    if not permitted:return data
    shots=w.data.get('shots',[]);best=run=0
    for shot in shots:
        run=run+1 if shot['made'] else 0;best=max(best,run)
    data.update(category=w.data['drill']['category'],skill=w.data['drill']['skill'],reps=w.data['reps'],best_streak=None if w.data.get('legacy') else best,
        shots=[dict(made=x['made'],x=x['x'],y=x['y']) for x in shots if x.get('x') is not None and x.get('y') is not None])
    return data

@router.get('/social/posts/me')
def own_posts(a=Depends(auth),s=Depends(db)):
    me=a[0].id;require_social(s,a[0]);return [dict(id=r.id,workout_id=r.workout_id,audience=r.audience,visible=not w.deleted and w.revision==r.workout_revision) for r,w in s.execute(select(Post,Workout).join(Workout,Workout.id==Post.workout_id).where(Post.author==me).limit(200))]

@router.delete('/social/posts/{post}')
def remove_post(post:UUID,a=Depends(auth),s=Depends(db)):
    me=a[0].id;lock_users(s,me);r=s.get(Post,str(post))
    if not r or r.author!=me:raise HTTPException(404,'Post unavailable')
    s.delete(r);commit(s);return {'deleted':True}

def export_social(s,me):
    p=s.get(SocialProfile,me)
    return {'identity':identity_view(p) if p else None,'follows':[dict(source=r.source,target=r.target,accepted=r.accepted,created=r.created) for r in s.scalars(select(Follow).where(or_(Follow.source==me,Follow.target==me)))], 'blocks':[r.target for r in s.scalars(select(Block).where(Block.source==me))],'posts':[dict(id=r.id,workout_id=r.workout_id,audience=r.audience,created=r.created) for r in s.scalars(select(Post).where(Post.author==me))]}
