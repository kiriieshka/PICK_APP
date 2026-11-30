from datetime import datetime,timezone
import uuid
from test_api import client,sample
from test_social import player,workout
from app.main import limits

def test_custom_battle_count():
    limits.clear();a,aid,_=player();b,bid,_=player()
    for n in [0,4,201,25.5,'25']:
        assert client.post('/v1/battles',headers=a,json={'opponent':bid,'shot_count':n}).status_code==422
    r=client.post('/v1/battles',headers=a,json={'opponent':bid,'shot_count':25});assert r.status_code==201,r.text
    assert r.json()['shot_count']==25
    path='/v1/battles/'+r.json()['id'];assert client.put(path+'/decision',headers=b,json={'accept':True}).json()['shot_count']==25
    def record(h,n,made):
        w=sample();now=datetime.now(timezone.utc).isoformat();w['started']=now;w['drill'].update(id='daily',title='Daily shooting',skill='Mid-Range',minutes=5,target=10)
        w['shots']=[dict(id=str(uuid.uuid4()),made=i<made,time=now,source='manual') for i in range(n)]
        r=client.put('/v1/workouts/'+w['id'],headers=h,json={'revision':0,'workout':w});assert r.status_code==200,r.text
        return w['id']
    assert client.put(path+'/entry',headers=a,json={'workout_id':record(a,10,7)}).status_code==422
    assert client.put(path+'/entry',headers=a,json={'workout_id':record(a,25,19)}).status_code==200
    r=client.put(path+'/entry',headers=b,json={'workout_id':record(b,25,18)});assert r.status_code==200,r.text
    assert r.json()['winner']==aid and r.json()['status']=='completed'

def test_public_profile_privacy():
    limits.clear();a,aid,_=player();b,bid,_=player();private=workout(a);public=workout(a)
    for w,audience in [(private,'followers'),(public,'public')]:
        assert client.post('/v1/social/posts',headers=a,json={'workout_id':w['id'],'audience':audience}).status_code==201
    path='/v1/social/players/'+aid;r=client.get(path,headers=b);assert r.status_code==200,r.text
    data=r.json();assert set(data)=={'player','achievements','posts','more'};assert set(data['player'])=={'id','handle','name','enabled','relationship'};assert len(data['posts'])==1 and data['achievements']==['First workout']
    assert 'workout_id' not in data['posts'][0] and 'shots' not in data['posts'][0]
    assert client.put('/v1/social/follows/'+aid,headers=b).status_code==200
    assert len(client.get(path,headers=b).json()['posts'])==1
    assert client.put('/v1/social/requests/'+bid,headers=a,json={'accept':True}).status_code==200
    assert len(client.get(path,headers=b).json()['posts'])==2
    assert client.put('/v1/social/blocks/'+bid,headers=a).status_code==200
    assert client.get(path,headers=b).status_code==404
    assert client.delete('/v1/account',headers=a).status_code==200
