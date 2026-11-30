import os,tempfile,json,uuid
from pathlib import Path
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select
from alembic.config import Config
from alembic import command

TEMP=tempfile.TemporaryDirectory()
os.environ['DATABASE_URL']='sqlite:///'+TEMP.name+'/test.db'
os.environ['PICK_DEV_MAIL']='1'
os.environ['PICK_MAIL_DIR']=TEMP.name+'/mail'
from app.main import app, limits
from app.db import Session
from app.models import User, Shot
command.upgrade(Config('alembic.ini'),'head')
client=TestClient(app)

def token(email,purpose):
    return next(x['token'] for p in Path(os.environ['PICK_MAIL_DIR']).glob('*.json') if (x:=json.loads(p.read_text()))['email']==email and x['purpose']==purpose)
def create():
    email=f'{uuid.uuid4()}@example.test'; pwd='Example-password-123'; b={'email':email,'password':pwd}
    assert client.post('/v1/auth/register',json=b|{'adult':True}).status_code==201
    assert client.post('/v1/auth/login',json=b).status_code==403
    t=token(email,'verify'); assert client.post('/v1/auth/verify-email',json={'token':t}).status_code==200
    assert client.post('/v1/auth/verify-email',json={'token':t}).status_code==400
    r=client.post('/v1/auth/login',json=b); assert r.status_code==200,r.text
    return b,r.json()
def header(s):return {'Authorization':'Bearer '+s['access_token']}
def sample():
    return {'id':str(uuid.uuid4()),'drill':{'id':'ft','title':'Free throw','category':'Shooting','skill':'Free Throw','difficulty':'Beginner','minutes':5,'target':10,'description':'Practice','equipment':'Ball','premium':False},'started':'2026-01-01T12:00:00Z','seconds':60,'reps':0,'shots':[{'id':str(uuid.uuid4()),'made':made,'time':'2026-01-01T12:00:01Z','x':0.5,'y':0.7,'source':'manual'} for made in [True,False,True]],'visibility':'Public','legacy':False}
@pytest.fixture(autouse=True)
def clear_rate():limits.clear()

def test_auth_rotation_and_reuse():
    b,s=create();h=header(s)
    assert client.get('/v1/profiles/me',headers=h).status_code==200
    r=client.post('/v1/auth/refresh',json={'token':s['refresh_token']});assert r.status_code==200
    assert client.get('/v1/profiles/me',headers=h).status_code==401
    assert client.post('/v1/auth/refresh',json={'token':s['refresh_token']}).status_code==401
    assert client.get('/v1/profiles/me',headers=header(r.json())).status_code==401
    with Session() as db:
        u=db.scalar(select(User).where(User.email==b['email']));assert u.password_hash.startswith('$argon2id$') and b['password'] not in u.password_hash

def test_workouts_idempotence_isolation_conflicts_delete():
    _,s=create();_,other=create();h=header(s);oh=header(other);w=sample();url='/v1/workouts/'+w['id'];body={'revision':0,'workout':w}
    assert client.put(url,json=body,headers=h).status_code==200
    assert client.put(url,json=body,headers=h).json()['revision']==1
    assert client.put(url,json=body,headers=oh).status_code==404
    assert client.get('/v1/workouts',headers=oh).json()==[]
    assert client.get('/v1/analytics',headers=h).json()['made']==2
    assert client.get('/v1/workouts',headers=h).json()[0]['workout']['visibility']=='Private'
    w['shots'][1]['made']=True
    assert client.put(url,json=body,headers=h).status_code==409
    body['revision']=1; assert client.put(url,json=body,headers=h).json()['revision']==2
    assert client.get('/v1/analytics',headers=h).json()['best_streak']==3
    with Session() as db:assert len(db.scalars(select(Shot).where(Shot.workout_id==w['id'])).all())==3
    assert client.delete(url+'?revision=1',headers=h).status_code==409
    assert client.delete(url+'?revision=2',headers=h).json()['deleted']
    assert client.delete(url+'?revision=2',headers=h).json()['revision']==3
    assert client.put(url,json=body,headers=h).status_code==409
    assert client.get('/v1/analytics',headers=h).json()['workouts']==0

def test_validation():
    _,s=create();h=header(s);w=sample();w['shots'][0]['x']=2
    assert client.put('/v1/workouts/'+w['id'],json={'revision':0,'workout':w},headers=h).status_code==422
    w=sample();w['shots'][1]['id']=w['shots'][0]['id'];assert client.put('/v1/workouts/'+w['id'],json={'revision':0,'workout':w},headers=h).status_code==422
    assert client.put('/v1/profiles/me',headers=h,json={'revision':1,'profile':{'name':'Test','age':17}}).status_code==422
    assert client.get('/v1/workouts').status_code==401

def test_password_reset_and_account_delete():
    b,s=create();h=header(s);assert client.post('/v1/auth/password/reset/request',json={'email':b['email']}).status_code==200
    t=token(b['email'],'reset');p='New-example-password';assert client.post('/v1/auth/password/reset/confirm',json={'token':t,'password':p}).status_code==200
    assert client.get('/v1/profiles/me',headers=h).status_code==401
    r=client.post('/v1/auth/login',json=b|{'password':p});assert r.status_code==200;h=header(r.json())
    assert client.get('/v1/account/export',headers=h).status_code==200
    assert client.delete('/v1/account',headers=h).status_code==200
    assert client.get('/v1/profiles/me',headers=h).status_code==401

def test_profile_revision_and_session_management():
    b,s=create();h=header(s);profile={'name':'Player','age':25}
    assert client.put('/v1/profiles/me',headers=h,json={'revision':1,'profile':profile}).json()['revision']==2
    assert client.put('/v1/profiles/me',headers=h,json={'revision':1,'profile':profile|{'name':'Other'}}).status_code==409
    r=client.post('/v1/auth/login',json=b).json();assert len(client.get('/v1/auth/sessions',headers=h).json())==2
    assert client.delete('/v1/auth/sessions/'+r['session_id'],headers=h).status_code==200
    assert client.get('/v1/profiles/me',headers=header(r)).status_code==401

def test_rate_limit_and_sensitive_validation():
    invalid={'email':'x','password':'secret'}
    r=client.post('/v1/auth/login',json=invalid)
    assert r.status_code==422 and 'secret' not in r.text
    for _ in range(15):client.post('/v1/auth/password/reset/request',json={'email':'missing@example.test'})
    assert client.post('/v1/auth/password/reset/request',json={'email':'missing@example.test'}).status_code==429
