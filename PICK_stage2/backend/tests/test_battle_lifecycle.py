from sqlalchemy import select
from app.db import Session
from app.team_models import Battle
from app import team_api
from test_api import client
from test_social import player
from test_team_play import result
from app.main import limits
import pytest

@pytest.fixture(autouse=True)
def clear_rate():limits.clear()

def invite(h,other):
    r=client.post('/v1/battles',headers=h,json={'opponent':other});assert r.status_code==201,r.text
    return r.json()

def test_invite_expiration_order_and_cleanup(monkeypatch):
    a,aid,_=player();b,bid,_=player()
    t=team_api.clock_ms();monkeypatch.setattr(team_api,'clock_ms',lambda:t)
    first=invite(a,bid);assert first['expires_at']-first['created']==300000
    t+=1000;second=invite(a,bid)
    assert [x['id'] for x in client.get('/v1/battles',headers=b).json()]==[second['id'],first['id']]
    t=first['expires_at']-1
    assert client.put('/v1/battles/'+first['id']+'/decision',headers=b,json={'accept':True}).status_code==200
    t=second['expires_at'];r=client.put('/v1/battles/'+second['id']+'/decision',headers=b,json={'accept':True});assert r.status_code==410
    with Session() as s:assert s.get(Battle,second['id']) is None
    third=invite(a,bid);t=third['expires_at'];team_api.cleanup_once()
    with Session() as s:assert s.get(Battle,third['id']) is None
    assert [x['id'] for x in client.get('/v1/battles',headers=a).json()]==[first['id']]

def test_cancel_decline_and_completed_score():
    a,aid,_=player();b,bid,_=player();c,cid,_=player()
    first=invite(a,bid);path='/v1/battles/'+first['id'];assert client.delete(path,headers=b).status_code==403
    assert client.put(path+'/decision',headers=b,json={'accept':False}).status_code==200
    second=invite(a,bid);assert client.delete('/v1/battles/'+second['id'],headers=a).status_code==200
    assert client.get('/v1/battles',headers=b).json()==[]
    third=invite(a,bid);path='/v1/battles/'+third['id'];assert client.put(path+'/decision',headers=b,json={'accept':True}).status_code==200
    wa=result(a,7);wb=result(b,7)
    assert client.put(path+'/entry',headers=a,json={'workout_id':wa['id']}).status_code==200
    assert client.get('/v1/battles',headers=b).json()[0]['winner'] is None
    r=client.put(path+'/entry',headers=b,json={'workout_id':wb['id']});assert r.status_code==200,r.text
    assert r.json()['winner']=='draw' and r.json()['status']=='completed'
    assert client.delete(path,headers=a).status_code==409
    wa['shots'][0]['made']=False
    assert client.put('/v1/workouts/'+wa['id'],headers=a,json={'revision':1,'workout':wa}).status_code==200
    r=client.get('/v1/battles',headers=a).json()[0];assert r['invalid_entries']==[aid] and r['own_workout_id']==wa['id']
    r=client.put(path+'/entry',headers=a,json={'workout_id':wa['id']});assert r.status_code==200,r.text
    assert r.json()['winner']==bid and r.json()['status']=='completed'
    fourth=invite(a,bid);fp='/v1/battles/'+fourth['id'];assert client.put(fp+'/decision',headers=b,json={'accept':True}).status_code==200
    wc=result(a,3);assert client.put(fp+'/entry',headers=a,json={'workout_id':wc['id']}).status_code==200
    assert client.delete(fp,headers=b).status_code==200
    assert [x['id'] for x in client.get('/v1/battles',headers=a).json()]==[third['id']]
    fifth=invite(a,cid);p='/v1/battles/'+fifth['id'];assert client.put(p+'/decision',headers=c,json={'accept':True}).status_code==200
    assert client.put(p+'/entry',headers=a,json={'workout_id':wc['id']}).status_code in (409,422)
