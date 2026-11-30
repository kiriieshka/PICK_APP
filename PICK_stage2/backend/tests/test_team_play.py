import uuid
from datetime import datetime, timezone
from test_api import client, sample
from test_social import player, workout
from app.main import limits
import pytest

@pytest.fixture(autouse=True)
def clear_rate():limits.clear()

def test_team_roles_and_consent():
    a,aid,_=player();b,bid,_=player();c,cid,_=player()
    t=client.post('/v1/teams',headers=a,json={'name':'PICK Five'});assert t.status_code==201,t.text
    path='/v1/teams/'+t.json()['id'];assert client.get(path,headers=b).status_code==404
    assert client.post(path+'/invites',headers=a,json={'user_id':bid,'role':'player'}).status_code==201
    assert client.get('/v1/teams/invites',headers=b).json()[0]['name']=='PICK Five'
    assert client.put(path+'/invite',headers=c,json={'accept':True}).status_code==404
    assert client.put(path+'/invite',headers=b,json={'accept':True}).status_code==200
    assert client.get(path+'/analytics',headers=b).status_code==403
    assert client.post(path+'/invites',headers=b,json={'user_id':cid}).status_code==403
    assert client.put(path+'/members/'+bid,headers=b,json={'role':'admin'}).status_code==403
    workout(b);assert client.get(path+'/analytics',headers=a).json()==[]
    assert client.put(path+'/share',headers=b,json={'share':True}).status_code==200
    assert client.get(path+'/analytics',headers=a).json()[0]['summary']['made']==7
    assert client.post(path+'/invites',headers=a,json={'user_id':cid,'role':'coach'}).status_code==201
    assert client.put(path+'/invite',headers=c,json={'accept':True}).status_code==200
    assert client.get(path+'/analytics',headers=c).json()[0]['summary']['attempts']==10
    assert client.put(path+'/share',headers=b,json={'share':False}).status_code==200
    assert client.get(path+'/analytics',headers=c).json()==[]
    assert client.put(path+'/share',headers=b,json={'share':True}).status_code==200
    assert client.put('/v1/social/blocks/'+cid,headers=b).status_code==200
    assert client.get(path+'/analytics',headers=c).json()==[]
    assert client.put(path+'/members/'+bid,headers=a,json={'role':'admin'}).status_code==200
    assert client.delete(path,headers=b).status_code==403
    assert client.delete(path+'/members/'+bid,headers=b).status_code==200
    assert client.get(path,headers=b).status_code==404
    assert client.get('/v1/account/export',headers=a).json()['team_play']['teams'][0]['id']==t.json()['id']
    assert client.delete('/v1/account',headers=a).status_code==200
    assert client.get('/v1/teams',headers=c).json()==[]

def result(h,made):
    w=sample();now=datetime.now(timezone.utc).isoformat();w['started']=now;w['drill'].update(id='daily',title='Daily shooting',skill='Mid-Range',minutes=5,target=10)
    w['shots']=[dict(id=str(uuid.uuid4()),made=i<made,time=now,source='manual') for i in range(10)]
    r=client.put('/v1/workouts/'+w['id'],headers=h,json={'revision':0,'workout':w});assert r.status_code==200,r.text
    return w

def test_battle_submission_and_revision():
    a,aid,_=player();b,bid,_=player();c,cid,_=player()
    r=client.post('/v1/battles',headers=a,json={'opponent':bid,'drill':'daily'});assert r.status_code==201,r.text
    path='/v1/battles/'+r.json()['id'];assert client.put(path+'/decision',headers=a,json={'accept':True}).status_code==409
    assert client.put(path+'/decision',headers=c,json={'accept':True}).status_code==404
    assert client.put(path+'/decision',headers=b,json={'accept':True}).status_code==200
    wa=result(a,7);wb=result(b,5)
    assert client.put(path+'/entry',headers=a,json={'workout_id':wb['id']}).status_code==404
    for _ in range(2):assert client.put(path+'/entry',headers=a,json={'workout_id':wa['id']}).status_code==200
    r=client.put(path+'/entry',headers=b,json={'workout_id':wb['id']});assert r.status_code==200,r.text
    assert r.json()['winner']==aid and r.json()['verified'] is False and r.json()['status']=='completed'
    new=client.post('/v1/battles',headers=a,json={'opponent':bid}).json();np='/v1/battles/'+new['id'];assert client.put(np+'/decision',headers=b,json={'accept':True}).status_code==200
    assert client.put(np+'/entry',headers=a,json={'workout_id':wa['id']}).status_code in (409,422)
    wa['shots'][0]['made']=False
    assert client.put('/v1/workouts/'+wa['id'],headers=a,json={'revision':1,'workout':wa}).status_code==200
    assert next(x for x in client.get('/v1/battles',headers=b).json() if x['id']==r.json()['id'])['winner'] is None
    assert client.put('/v1/social/blocks/'+aid,headers=b).status_code==200
    assert client.get('/v1/battles',headers=a).json()==[]
