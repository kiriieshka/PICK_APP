"""Test passes, registrations and opt-in foreground court presence."""
import base64,binascii,io,math,os,asyncio,logging
from contextlib import suppress
from typing import Literal
from uuid import UUID
from fastapi import APIRouter,Depends,HTTPException
from pydantic import Field,field_validator
from sqlalchemy import select,delete,func
from PIL import Image,ImageOps
from .main import auth,commit
from .db import db, Session
from .schemas import Strict
from .social_api import require_social,adult,lock_users
from .team_api import membership
from .team_models import Team
from .security import now,uid,audit
from .events_models import PersonalPass,TeamPass,PridurocEntry,Court,CourtPresence
router=APIRouter(prefix='/v1',tags=['Priduroc Battle','Courts'])
TTL=120
RADIUS=75
MAX_ACCURACY=35
Category=Literal['1v1','3v3','5v5']
def dev():return os.getenv('PICK_DEV_ENTITLEMENTS')=='1' and os.getenv('PICK_DEV_MAIL')=='1'
def admin(u):return u.verified and u.email.lower() in {x.strip().lower() for x in os.getenv('PICK_ADMIN_EMAILS','').split(',') if x.strip()}
def require_admin(s,u):
    adult(s,u)
    if not admin(u):raise HTTPException(403,'Platform administrator required')
def pass_view(row):return {'active':bool(row and row.expires>now() and dev()),'expires':row.expires if row else None,'source':'test' if row else None,'test_available':dev()}
def owner(s,u,tid,lock=False):
    require_social(s,u);t,m=membership(s,tid,u.id,roles=['owner'],lock=lock)
    if t.owner!=u.id:raise HTTPException(403,'Team owner required')
    return t
@router.get('/passes/personal')
def personal(a=Depends(auth),s=Depends(db)):
    adult(s,a[0]);return pass_view(s.get(PersonalPass,a[0].id))
@router.post('/passes/personal/test')
def test_personal(a=Depends(auth),s=Depends(db)):
    adult(s,a[0])
    if not dev():raise HTTPException(403,'Test subscriptions disabled')
    lock_users(s,a[0].id);r=s.get(PersonalPass,a[0].id)
    if not r:r=PersonalPass(user_id=a[0].id,expires=0);s.add(r)
    r.expires=now()+30*86400;audit(s,a[0].id,'test_personal_pass');commit(s);return pass_view(r)
@router.get('/teams/{tid}/pass')
def team_pass(tid:UUID,a=Depends(auth),s=Depends(db)):
    require_social(s,a[0]);t,m=membership(s,str(tid),a[0].id)
    return pass_view(s.get(TeamPass,t.id))|{'can_manage':t.owner==a[0].id}
@router.post('/teams/{tid}/pass/test')
def test_team_pass(tid:UUID,a=Depends(auth),s=Depends(db)):
    t=owner(s,a[0],str(tid),True)
    if not dev():raise HTTPException(403,'Test subscriptions disabled')
    r=s.get(TeamPass,t.id)
    if not r:r=TeamPass(team_id=t.id,expires=0);s.add(r)
    r.expires=now()+30*86400;audit(s,a[0].id,'test_team_pass');commit(s);return pass_view(r)|{'can_manage':True}
class Registration(Strict):
    category:Category
    team_id:UUID|None=None
def entry_view(s,e):
    r=s.get(TeamPass,e.team_id) if e.team_id else s.get(PersonalPass,e.user_id)
    return {'id':e.id,'category':e.category,'team_id':e.team_id,'created':e.created,'eligible':pass_view(r)['active']}
@router.get('/priduroc')
def registrations(a=Depends(auth),s=Depends(db)):
    require_social(s,a[0]);who=a[0].id
    owned=list(s.scalars(select(Team).where(Team.owner==who)))
    entries=s.scalars(select(PridurocEntry).where((PridurocEntry.user_id==who)|(PridurocEntry.team_id.in_([t.id for t in owned])))).all()
    return {'personal':pass_view(s.get(PersonalPass,who)),'teams':[{'id':t.id,'name':t.name,'pass':pass_view(s.get(TeamPass,t.id))} for t in owned], 'entries':[entry_view(s,e) for e in entries]}
@router.post('/priduroc/registrations',status_code=201)
def register(body:Registration,a=Depends(auth),s=Depends(db)):
    u=a[0];require_social(s,u);lock_users(s,u.id)
    if body.category=='5v5':
        if body.team_id is None:raise HTTPException(422,'Choose your team')
        t=owner(s,u,str(body.team_id),True);tid=t.id;who=None;ent=s.get(TeamPass,tid)
        q=select(PridurocEntry).where(PridurocEntry.category==body.category,PridurocEntry.team_id==tid)
    else:
        if body.team_id is not None:raise HTTPException(422,'Individual registration does not take a team')
        tid=None;who=u.id;ent=s.get(PersonalPass,who)
        q=select(PridurocEntry).where(PridurocEntry.category==body.category,PridurocEntry.user_id==who)
    if not pass_view(ent)['active']:raise HTTPException(403,'Active team subscription required' if tid else 'Active personal subscription required')
    e=s.scalar(q)
    if not e:
        e=PridurocEntry(id=uid(),category=body.category,user_id=who,team_id=tid,created=now());s.add(e);commit(s)
    return entry_view(s,e)
@router.delete('/priduroc/registrations/{eid}')
def cancel(eid:UUID,a=Depends(auth),s=Depends(db)):
    require_social(s,a[0]);e=s.get(PridurocEntry,str(eid))
    if not e:raise HTTPException(404,'Registration unavailable')
    if e.team_id:owner(s,a[0],e.team_id,True)
    elif e.user_id!=a[0].id:raise HTTPException(404,'Registration unavailable')
    s.delete(e);commit(s);return {'cancelled':True}
class Coordinates(Strict):
    lat:float=Field(ge=-90,le=90,allow_inf_nan=False)
    lon:float=Field(ge=-180,le=180,allow_inf_nan=False)
class Position(Coordinates):
    accuracy:float=Field(ge=0,le=10000,allow_inf_nan=False)
    consent:Literal[True]
class CourtSearch(Strict):
    position:Coordinates|None=None
    offset:int=Field(0,ge=0,le=100000)
    limit:int=Field(20,ge=1,le=30)
class CourtInput(Coordinates):
    name:str=Field(min_length=1,max_length=100)
    address:str=Field(min_length=1,max_length=300)
    photo:str=Field(min_length=4,max_length=1500000)
    @field_validator('name','address')
    @classmethod
    def clean(cls,v):
        if not v.strip():raise ValueError('Empty field')
        return v.strip()
def image_bytes(value):
    try:
        raw=base64.b64decode(value,validate=True)
        with Image.open(io.BytesIO(raw)) as im:
            if im.format not in ('JPEG','PNG','WEBP') or im.width*im.height>12_000_000:raise ValueError('Unsupported image')
            im=ImageOps.exif_transpose(im).convert('RGB');im.thumbnail((720,480));out=io.BytesIO();im.save(out,format='JPEG',quality=78,optimize=True)
            if out.tell()>200000:raise ValueError('Image too large')
            return out.getvalue()
    except (ValueError,OSError,binascii.Error,Image.DecompressionBombError):raise HTTPException(422,'Choose a valid court photo under 1 MB')
def distance(lat,lon,b_lat,b_lon):
    a,b=math.radians(lat),math.radians(b_lat);dlat=b-a;dlon=math.radians(b_lon-lon)
    h=math.sin(dlat/2)**2+math.cos(a)*math.cos(b)*math.sin(dlon/2)**2
    return 6371000*2*math.asin(math.sqrt(min(1,max(0,h))))
def cleanup(s):s.execute(delete(CourtPresence).where(CourtPresence.expires<=now()))
def counts(s,ids):return dict(s.execute(select(CourtPresence.court_id,func.count()).where(CourtPresence.court_id.in_(ids),CourtPresence.expires>now()).group_by(CourtPresence.court_id)).all())
def court_view(c,n,dist=None):return {'id':c.id,'name':c.name,'address':c.address,'lat':c.lat,'lon':c.lon,'players':n,'distance_m':round(dist) if dist is not None else None}
@router.get('/courts/access')
def court_access(a=Depends(auth),s=Depends(db)):
    adult(s,a[0]);return {'admin':admin(a[0])}
@router.post('/courts/search')
def courts(body:CourtSearch,a=Depends(auth),s=Depends(db)):
    adult(s,a[0]);cleanup(s);commit(s)
    if body.position:
        p=body.position
        rows=sorted(s.scalars(select(Court)).all(),key=lambda c:(distance(p.lat,p.lon,c.lat,c.lon),c.id))
        page=rows[body.offset:body.offset+body.limit+1]
    else:page=s.scalars(select(Court).order_by(Court.name,Court.id).offset(body.offset).limit(body.limit+1)).all()
    items=page[:body.limit];n=counts(s,[c.id for c in items]);p=body.position
    return {'items':[court_view(c,n.get(c.id,0),distance(p.lat,p.lon,c.lat,c.lon) if p else None) for c in items],'more':len(page)>body.limit}
@router.get('/courts/{cid}/photo')
def photo(cid:UUID,a=Depends(auth),s=Depends(db)):
    adult(s,a[0]);c=s.get(Court,str(cid))
    if not c:raise HTTPException(404,'Court unavailable')
    return {'photo':base64.b64encode(c.photo).decode('ascii')}
@router.post('/courts',status_code=201)
def add_court(body:CourtInput,a=Depends(auth),s=Depends(db)):
    require_admin(s,a[0]);photo=image_bytes(body.photo)
    c=Court(id=uid(),name=body.name,address=body.address,lat=body.lat,lon=body.lon,photo=photo);s.add(c);audit(s,a[0].id,'court_create');commit(s);return court_view(c,0)
@router.put('/courts/presence')
def presence(body:Position,a=Depends(auth),s=Depends(db)):
    require_social(s,a[0]);who=a[0].id;lock_users(s,who);cleanup(s);old=s.get(CourtPresence,who)
    chosen=None
    if body.accuracy<=MAX_ACCURACY:
        candidates=s.scalars(select(Court).where(Court.lat.between(body.lat-.001,body.lat+.001))).all()
        close=sorted(((distance(body.lat,body.lon,c.lat,c.lon),c.id) for c in candidates))
        if close and close[0][0]+body.accuracy<=RADIUS:chosen=close[0][1]
    if chosen:
        if old:old.court_id=chosen;old.expires=now()+TTL
        else:s.add(CourtPresence(user_id=who,court_id=chosen,expires=now()+TTL))
    elif old:s.delete(old)
    commit(s);return {'court_id':chosen,'expires':now()+TTL if chosen else None}
@router.delete('/courts/presence')
def leave(a=Depends(auth),s=Depends(db)):
    lock_users(s,a[0].id);s.execute(delete(CourtPresence).where(CourtPresence.user_id==a[0].id));commit(s);return {'cleared':True}
@router.delete('/courts/{cid}')
def remove_court(cid:UUID,a=Depends(auth),s=Depends(db)):
    require_admin(s,a[0]);c=s.get(Court,str(cid))
    if not c:raise HTTPException(404,'Court unavailable')
    s.delete(c);audit(s,a[0].id,'court_delete');commit(s);return {'deleted':True}
def export_events(s,who):
    owned=list(s.scalars(select(Team.id).where(Team.owner==who)))
    entries=s.scalars(select(PridurocEntry).where((PridurocEntry.user_id==who)|(PridurocEntry.team_id.in_(owned)))).all()
    row=s.get(CourtPresence,who)
    return {'personal_pass':pass_view(s.get(PersonalPass,who)),'team_passes':[{'team_id':i,**pass_view(s.get(TeamPass,i))} for i in owned],'priduroc':[entry_view(s,e) for e in entries],'court_presence':{'court_id':row.court_id,'expires':row.expires} if row and row.expires>now() else None}

# Physical deletion of expired leases, even when nobody opens the directory.
_cleanup_task=None
def purge_expired():
    with Session() as s:
        cleanup(s);s.commit()
async def purge_loop():
    while True:
        try:await asyncio.to_thread(purge_expired)
        except Exception:logging.getLogger(__name__).exception('Court lease cleanup failed')
        await asyncio.sleep(60)
@router.on_event('startup')
async def start_court_cleanup():
    global _cleanup_task
    _cleanup_task=asyncio.create_task(purge_loop())
@router.on_event('shutdown')
async def stop_court_cleanup():
    global _cleanup_task
    if _cleanup_task:
        _cleanup_task.cancel()
        with suppress(asyncio.CancelledError):await _cleanup_task
        _cleanup_task=None
