import uuid
import pytest
from test_api import client, token, header
from test_social import player, workout
from app.main import limits
from app.db import Session
from app.chat_models import TeamMessage
from sqlalchemy import select

@pytest.fixture(autouse=True)
def clear_rate(): limits.clear()

def test_registration_identity_fixed_and_feed_following_only():
    watcher,watcher_id,_=player()
    name='Registered Player';handle='reg_'+uuid.uuid4().hex[:12];email=f'{uuid.uuid4()}@example.test'
    creds={'email':email,'password':'Example-password-123'}
    body=creds|{'adult':True,'profile':{'name':name,'nickname':handle,'age':25}}
    assert client.post('/v1/auth/register',json=body).status_code==201
    assert client.get('/v1/social/players',headers=watcher,params={'q':handle}).json()==[]
    assert client.post('/v1/auth/verify-email',json={'token':token(email,'verify')}).status_code==200
    sess=client.post('/v1/auth/login',json=creds).json();h=header(sess);uid=sess['user_id']
    assert client.get('/v1/social/me',headers=h).json()['handle']==handle
    assert client.put('/v1/social/me',headers=h,json={'name':'Other','handle':handle,'enabled':True}).status_code==409
    row=client.put('/v1/profiles/me',headers=h,json={'revision':1,'profile':{'name':'Other','nickname':'changed','age':25,'height':190}}).json()
    assert row['profile']['name']==name and row['profile']['nickname']==handle and row['profile']['height']==190
    w=workout(h);assert client.post('/v1/social/posts',headers=h,json={'workout_id':w['id'],'audience':'public'}).status_code==201
    url='/v1/social/feed?following_only=true'
    assert len(client.get(url,headers=h).json())==1
    assert client.get(url,headers=watcher).json()==[]
    client.put('/v1/social/follows/'+uid,headers=watcher);assert client.get(url,headers=watcher).json()==[]
    client.put('/v1/social/requests/'+watcher_id,headers=h,json={'accept':True});assert len(client.get(url,headers=watcher).json())==1
    client.delete('/v1/social/follows/'+uid,headers=watcher);assert client.get(url,headers=watcher).json()==[]
    assert client.post('/v1/auth/register',json=body|{'email':f'{uuid.uuid4()}@example.test'}).status_code==409
    assert client.delete('/v1/account',headers=h).status_code==200

def test_chat_access_pagination_retry_and_removal():
    a,aid,_=player();b,bid,_=player();c,cid,_=player()
    team=client.post('/v1/teams',headers=a,json={'name':'Chat Team'}).json()['id'];path='/v1/teams/'+team;url=path+'/messages'
    body={'client_id':str(uuid.uuid4()),'text':'Hello team'}
    assert client.get(url).status_code==401
    assert client.get(url,headers=b).status_code==404
    assert client.post(url,headers=b,json=body).status_code==404
    assert client.post(path+'/invites',headers=a,json={'user_id':bid}).status_code==201
    assert client.get(url,headers=b).status_code==404
    assert client.put(path+'/invite',headers=b,json={'accept':True}).status_code==200
    r=client.post(url,headers=a,json=body);assert r.status_code==201,r.text
    assert client.post(url,headers=a,json=body).json()['id']==r.json()['id']
    assert client.post(url,headers=a,json=body|{'text':'Different'}).status_code==409
    assert client.post(url,headers=b,json={'client_id':str(uuid.uuid4()),'text':'  '}).status_code==422
    assert client.post(url,headers=b,json={'client_id':str(uuid.uuid4()),'text':'x'*1001}).status_code==422
    assert client.post(url,headers=b,json={'client_id':str(uuid.uuid4()),'text':'Ready!'}).status_code==201
    latest=client.get(url,headers=b,params={'limit':1}).json();assert latest['messages'][0]['mine'] is True
    older=client.get(url,headers=b,params={'before':latest['before']}).json();assert older['messages'][0]['text']=='Hello team' and not older['messages'][0]['mine']
    assert client.get(url,headers=c).status_code==404
    assert len(client.get('/v1/account/export',headers=b).json()['team_messages'])==1
    assert client.delete(path+'/members/'+bid,headers=a).status_code==200
    assert client.get(url,headers=b).status_code==404 and client.post(url,headers=b,json=body).status_code==404
    assert client.delete(path,headers=a).status_code==200
    with Session() as db:assert db.scalars(select(TeamMessage).where(TeamMessage.team_id==team)).all()==[]

def test_chat_blocked_messages_and_account_delete():
    a,aid,_=player();b,bid,_=player();c,cid,_=player()
    team=client.post('/v1/teams',headers=a,json={'name':'Chat Team'}).json()['id'];path='/v1/teams/'+team;url=path+'/messages'
    for h,who in [(b,bid),(c,cid)]:
        assert client.post(path+'/invites',headers=a,json={'user_id':who}).status_code==201
        assert client.put(path+'/invite',headers=h,json={'accept':True}).status_code==200
    assert client.post(url,headers=b,json={'client_id':str(uuid.uuid4()),'text':'B message'}).status_code==201
    assert client.post(url,headers=c,json={'client_id':str(uuid.uuid4()),'text':'C message'}).status_code==201
    assert client.put('/v1/social/blocks/'+cid,headers=b).status_code==200
    assert [m['text'] for m in client.get(url,headers=b).json()['messages']]==['B message']
    assert [m['text'] for m in client.get(url,headers=c).json()['messages']]==['C message']
    assert client.delete('/v1/account',headers=b).status_code==200
    assert [m['text'] for m in client.get(url,headers=a).json()['messages']]==['C message']
