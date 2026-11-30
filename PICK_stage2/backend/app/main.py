from collections import defaultdict, deque
from threading import Lock
from uuid import UUID
from fastapi import FastAPI, Depends, HTTPException, Request
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from sqlalchemy import select, update, delete, text
from sqlalchemy.exc import IntegrityError
from .db import db
from .models import User, Profile, LoginSession, EmailToken, Workout, Shot
from .schemas import Credentials, Register, Email, Token, Reset, ProfileWrite, WorkoutWrite
from .security import now, uid, digest, ph, check, audit, issue_session, revoke_family, email_token, deliver

app=FastAPI(title='PICK API',version='2.12.0')
bearer=HTTPBearer(auto_error=False)
@app.exception_handler(RequestValidationError)
async def validation_error(request, exc):
    # Do not echo credential/token input in validation responses.
    return JSONResponse(status_code=422,content={'detail':'Invalid request fields','fields':[{'location':list(e['loc']),'type':e['type']} for e in exc.errors()]})
# Single-worker development limiter. Production must use shared Redis/gateway rate limits.
limits=defaultdict(deque); lock=Lock()
def throttle(request:Request):
    key=(request.client.host if request.client else 'unknown',request.url.path)
    t=now()
    with lock:
        if len(limits)>10000:
            for k in list(limits):
                if not limits[k] or limits[k][-1]<t-300: del limits[k]
        q=limits[key]
        while q and q[0]<=t-300:q.popleft()
        if len(q)>=15:raise HTTPException(429,'Too many attempts; retry in five minutes')
        q.append(t)
def commit(s):
    try:s.commit()
    except IntegrityError:
        s.rollback(); raise HTTPException(409,'Conflicting data')
def auth(credentials:HTTPAuthorizationCredentials|None=Depends(bearer),s=Depends(db)):
    if not credentials:raise HTTPException(401,'Sign in required')
    row=s.scalar(select(LoginSession).where(LoginSession.access_hash==digest(credentials.credentials),LoginSession.revoked==False,LoginSession.access_until>now()))
    if not row:raise HTTPException(401,'Session expired or revoked')
    user=s.get(User,row.user_id)
    if not user or not user.verified:raise HTTPException(401,'Sign in required')
    return user,row

def own(s,user,lock=False):
    q=select(Profile).where(Profile.user_id==user.id)
    if lock:q=q.with_for_update()
    p=s.scalar(q)
    if not p:raise HTTPException(404,'Profile missing')
    return p

def send(s,user,purpose):
    token=email_token(s,user,purpose)
    try:deliver(user.email,purpose,token)
    except Exception:
        s.rollback();raise HTTPException(503,'Email delivery unavailable')

@app.get('/health')
def health(s=Depends(db)):
    s.execute(text('SELECT 1'));return {'status':'ok'}

@app.post('/v1/auth/register',status_code=201,dependencies=[Depends(throttle)])
def register(body:Register,s=Depends(db)):
    if s.scalar(select(User).where(User.email==body.email)):raise HTTPException(409,'Account unavailable; try sign in or reset')
    u=User(id=uid(),email=body.email,password_hash=ph.hash(body.password),verified=False,created=now());s.add(u);s.flush()
    data={}
    if body.profile is not None:
        from .social_api import Identity
        from .social_models import SocialProfile
        try: identity=Identity(handle=body.profile.nickname.strip().lower(),name=body.profile.name,enabled=True)
        except ValueError: raise HTTPException(422,'Choose a name and a unique nickname (3–30 lowercase Latin letters, digits or underscore)')
        if s.scalar(select(SocialProfile).where(SocialProfile.handle==identity.handle)):raise HTTPException(409,'Nickname already in use')
        data=body.profile.model_dump()|{'privacy':'Private','name':identity.name,'nickname':identity.handle}
        s.add(SocialProfile(user_id=u.id,handle=identity.handle,name=identity.name,enabled=True))
    s.add(Profile(id=uid(),user_id=u.id,data=data,revision=1));send(s,u,'verify');audit(s,u.id,'register');commit(s)
    return {'message':'Check your email for verification token'}

@app.post('/v1/auth/verify-email',dependencies=[Depends(throttle)])
def verify(body:Token,s=Depends(db)):
    row=s.scalar(select(EmailToken).where(EmailToken.token_hash==digest(body.token)).with_for_update())
    if not row or row.purpose!='verify' or row.used or row.expires<=now():raise HTTPException(400,'Invalid or expired token')
    row.used=True;u=s.get(User,row.user_id);u.verified=True;audit(s,u.id,'verify_email');commit(s);return {'message':'Email verified'}

@app.post('/v1/auth/login',dependencies=[Depends(throttle)])
def login(body:Credentials,s=Depends(db)):
    u=s.scalar(select(User).where(User.email==body.email));valid=check(body.password,u.password_hash if u else None)
    if not u or not valid:raise HTTPException(401,'Invalid credentials')
    if not u.verified:raise HTTPException(403,'Verify email first')
    result=issue_session(s,u.id);audit(s,u.id,'login');commit(s);return result

@app.post('/v1/auth/refresh',dependencies=[Depends(throttle)])
def refresh(body:Token,s=Depends(db)):
    row=s.scalar(select(LoginSession).where(LoginSession.refresh_hash==digest(body.token)).with_for_update())
    if not row:raise HTTPException(401,'Invalid refresh token')
    if row.rotated:
        revoke_family(s,row.family);audit(s,row.user_id,'refresh_reuse');commit(s);raise HTTPException(401,'Session revoked; sign in again')
    if row.revoked or row.refresh_until<=now():raise HTTPException(401,'Refresh expired')
    row.revoked=True;row.rotated=True;result=issue_session(s,row.user_id,row.family,row.refresh_until);commit(s);return result

@app.post('/v1/auth/logout')
def logout(a=Depends(auth),s=Depends(db)):
    revoke_family(s,a[1].family);s.execute(delete(CourtPresence).where(CourtPresence.user_id==a[0].id));audit(s,a[0].id,'logout');commit(s);return {'message':'Signed out'}

@app.get('/v1/auth/sessions')
def sessions(a=Depends(auth),s=Depends(db)):
    rows=s.scalars(select(LoginSession).where(LoginSession.user_id==a[0].id,LoginSession.revoked==False,LoginSession.refresh_until>now())).all()
    return [{'id':r.id,'created':r.created,'current':r.id==a[1].id} for r in rows]

@app.delete('/v1/auth/sessions/{sid}')
def revoke(sid:UUID,a=Depends(auth),s=Depends(db)):
    row=s.scalar(select(LoginSession).where(LoginSession.id==str(sid),LoginSession.user_id==a[0].id))
    if not row:raise HTTPException(404,'Session not found')
    revoke_family(s,row.family);audit(s,a[0].id,'revoke_session');commit(s);return {'message':'Revoked'}

@app.post('/v1/auth/password/reset/request',dependencies=[Depends(throttle)])
def request_reset(body:Email,s=Depends(db)):
    u=s.scalar(select(User).where(User.email==body.email.strip().lower()))
    if u:send(s,u,'reset' if u.verified else 'verify');commit(s)
    return {'message':'If an account exists, check your email'}

@app.post('/v1/auth/password/reset/confirm',dependencies=[Depends(throttle)])
def reset(body:Reset,s=Depends(db)):
    row=s.scalar(select(EmailToken).where(EmailToken.token_hash==digest(body.token)).with_for_update())
    if not row or row.purpose!='reset' or row.used or row.expires<=now():raise HTTPException(400,'Invalid or expired token')
    row.used=True;u=s.get(User,row.user_id);u.password_hash=ph.hash(body.password)
    s.execute(update(LoginSession).where(LoginSession.user_id==u.id).values(revoked=True));s.execute(update(EmailToken).where(EmailToken.user_id==u.id,EmailToken.purpose=='reset').values(used=True));audit(s,u.id,'password_reset');commit(s);return {'message':'Password changed'}

@app.get('/v1/profiles/me')
def profile(a=Depends(auth),s=Depends(db)):
    p=own(s,a[0]);return {'id':p.id,'user_id':a[0].id,'revision':p.revision,'profile':p.data}

@app.put('/v1/profiles/me')
def save_profile(body:ProfileWrite,a=Depends(auth),s=Depends(db)):
    p=own(s,a[0],True);data=body.profile.model_dump()|{'privacy':'Private'}
    from .social_models import SocialProfile
    identity=s.get(SocialProfile,a[0].id)
    if identity:
        data['name']=identity.name;data['nickname']=identity.handle
    if p.data!=data:
        if p.revision!=body.revision:raise HTTPException(409,'Profile revision conflict')
        p.data=data;p.revision+=1;commit(s)
    return {'id':p.id,'user_id':a[0].id,'revision':p.revision,'profile':p.data}

def workout_view(w):return {'id':w.id,'revision':w.revision,'deleted':w.deleted,'workout':None if w.deleted else w.data,'verified':False}

@app.get('/v1/workouts')
def list_workouts(offset:int=0,limit:int=100,a=Depends(auth),s=Depends(db)):
    if offset<0 or not 1<=limit<=100:raise HTTPException(422,'Invalid pagination')
    p=own(s,a[0]);rows=s.scalars(select(Workout).where(Workout.profile_id==p.id).order_by(Workout.id).offset(offset).limit(limit)).all();return [workout_view(w) for w in rows]

@app.put('/v1/workouts/{wid}')
def write_workout(wid:UUID,body:WorkoutWrite,a=Depends(auth),s=Depends(db)):
    p=own(s,a[0],True);w=s.get(Workout,str(wid))
    if body.workout.id!=wid:raise HTTPException(422,'Workout ID mismatch')
    if w and w.profile_id!=p.id:raise HTTPException(404,'Workout unavailable')
    data=body.workout.model_dump(mode='json');data['visibility']='Private'
    if w and not w.deleted and w.data==data:return workout_view(w)
    if w and (w.deleted or body.revision!=w.revision) or not w and body.revision!=0:raise HTTPException(409,'Workout revision conflict')
    if not w:
        w=Workout(id=str(wid),profile_id=p.id,revision=0,deleted=False);s.add(w)
    w.data=data;w.started=data['started'];w.seconds=data['seconds'];w.reps=data['reps'];w.attempts=len(data['shots']);w.made=sum(x['made'] for x in data['shots']);w.revision+=1
    best=current=0
    for shot in data['shots']:
        current=current+1 if shot['made'] else 0;best=max(best,current)
    w.best_streak=None if data['legacy'] else best
    try:
        s.flush();s.execute(delete(Shot).where(Shot.workout_id==w.id))
        for i,shot in enumerate(data['shots']):s.add(Shot(id=shot['id'],workout_id=w.id,ordinal=i,data=shot))
        commit(s)
    except IntegrityError:s.rollback();raise HTTPException(409,'Shot identifier conflict')
    return workout_view(w)

@app.delete('/v1/workouts/{wid}')
def remove_workout(wid:UUID,revision:int,a=Depends(auth),s=Depends(db)):
    p=own(s,a[0],True);w=s.get(Workout,str(wid))
    if not w or w.profile_id!=p.id:raise HTTPException(404,'Workout unavailable')
    if not w.deleted:
        if w.revision!=revision:raise HTTPException(409,'Workout revision conflict')
        w.deleted=True;w.revision+=1;w.data={};w.attempts=w.made=w.seconds=w.reps=0;w.best_streak=None;s.execute(delete(Shot).where(Shot.workout_id==w.id));commit(s)
    return workout_view(w)

@app.get('/v1/analytics')
def analytics(a=Depends(auth),s=Depends(db)):
    p=own(s,a[0]);rows=s.scalars(select(Workout).where(Workout.profile_id==p.id,Workout.deleted==False)).all();attempts=sum(w.attempts for w in rows);made=sum(w.made for w in rows)
    return {'workouts':len(rows),'seconds':sum(w.seconds for w in rows),'attempts':attempts,'made':made,'missed':attempts-made,'accuracy':made/attempts if attempts else None,'best_streak':max((w.best_streak or 0 for w in rows),default=0),'verified':False}

@app.get('/v1/account/export')
def export(a=Depends(auth),s=Depends(db)):
    p=own(s,a[0]);return {'email':a[0].email,'profile':p.data,'workouts':[workout_view(w) for w in s.scalars(select(Workout).where(Workout.profile_id==p.id,Workout.deleted==False))],'social':export_social(s,a[0].id),'team_play':export_teams(s,a[0].id),'team_messages':export_messages(s,a[0].id),'events':export_events(s,a[0].id)}

@app.delete('/v1/account')
def remove_account(a=Depends(auth),s=Depends(db)):
    s.delete(a[0]);commit(s);return {'message':'Server account deleted'}

from .social_api import router as social_router, export_social
app.include_router(social_router)
from .team_api import router as team_router, export_teams
app.include_router(team_router)

from .chat_api import router as chat_router, export_messages
app.include_router(chat_router)

from .events_api import router as events_router, export_events
from .events_models import CourtPresence
app.include_router(events_router)
