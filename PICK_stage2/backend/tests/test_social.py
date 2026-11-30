import uuid
from test_api import client, create, header, sample
from app.main import limits
import pytest

@pytest.fixture(autouse=True)
def clear_rate():limits.clear()

def player():
    _,session=create();h=header(session);handle='p_'+uuid.uuid4().hex[:12]
    assert client.put('/v1/profiles/me',headers=h,json={'revision':1,'profile':{'name':'Private Legal Name','age':25,'height':190}}).status_code==200
    body={'name':'Public Player','handle':handle,'enabled':True}
    assert client.put('/v1/social/me',headers=h,json=body).status_code==200
    return h,session['user_id'],body

def workout(h):
    w=sample();w['drill'].update(id='free',title='Free throw routine',minutes=8,target=20)
    w['shots']=[dict(id=str(uuid.uuid4()),made=i<7,time='2026-01-01T12:00:01Z',source='manual') for i in range(10)]
    r=client.put('/v1/workouts/'+w['id'],headers=h,json={'revision':0,'workout':w});assert r.status_code==200,r.text
    return w

def test_private_opt_in_and_follow_feed_block():
    a,aid,ab=player();b,bid,bb=player();w=workout(a)
    assert client.get('/v1/social/feed',headers=b).json()==[]
    r=client.get('/v1/social/players',headers=b,params={'q':ab['handle']}).json();assert len(r)==1 and r[0]['id']==aid
    assert 'Private Legal Name' not in str(r) and 'height' not in str(r) and 'email' not in str(r)
    post=client.post('/v1/social/posts',headers=a,json={'workout_id':w['id'],'audience':'followers'});assert post.status_code==201,post.text
    assert client.get('/v1/social/feed',headers=b).json()==[]
    assert client.put('/v1/social/follows/'+aid,headers=b).json()['relationship']=='pending'
    assert client.get('/v1/social/requests',headers=a).json()[0]['id']==bid
    assert client.get('/v1/social/feed',headers=b).json()==[]
    assert client.put('/v1/social/requests/'+bid,headers=a,json={'accept':True}).status_code==200
    feed=client.get('/v1/social/feed',headers=b).json();assert feed[0]['made']==7 and feed[0]['verified'] is False and 'shots' not in feed[0]
    assert client.delete('/v1/social/posts/'+post.json()['id'],headers=b).status_code==404
    assert client.post('/v1/social/posts',headers=b,json={'workout_id':w['id']}).status_code==404
    assert client.put('/v1/social/blocks/'+bid,headers=a).status_code==200
    assert client.get('/v1/social/feed',headers=b).json()==[]
    assert client.get('/v1/social/players',headers=b,params={'q':ab['handle']}).json()==[]
    assert client.put('/v1/social/follows/'+aid,headers=b).status_code==404
    assert client.delete('/v1/social/blocks/'+bid,headers=a).status_code==200
    assert client.get('/v1/social/feed',headers=b).json()==[]

def test_public_edit_deletion_and_opt_out():
    a,aid,ab=player();b,bid,bb=player();w=workout(a)
    assert client.post('/v1/social/posts',headers=a,json={'workout_id':w['id'],'audience':'public'}).status_code==201
    assert client.get('/v1/social/feed',headers=b).json()[0]['made']==7
    w['shots'][0]['made']=False
    assert client.put('/v1/workouts/'+w['id'],headers=a,json={'revision':1,'workout':w}).status_code==200
    assert client.get('/v1/social/feed',headers=b).json()==[]
    assert client.get('/v1/social/posts/me',headers=a).json()[0]['visible'] is False
    assert client.post('/v1/social/posts',headers=a,json={'workout_id':w['id'],'audience':'public'}).status_code==201
    assert client.get('/v1/social/feed',headers=b).json()[0]['made']==6
    assert client.delete('/v1/workouts/'+w['id']+'?revision=2',headers=a).status_code==200
    assert client.get('/v1/social/feed',headers=b).json()==[]
    assert client.put('/v1/social/me',headers=a,json=ab|{'enabled':False}).status_code==200
    assert client.get('/v1/social/players',headers=b,params={'q':ab['handle']}).json()==[]
    assert client.get('/v1/social/feed',headers=a).status_code==403

def test_ratings_and_account_delete():
    a,aid,ab=player();b,bid,bb=player();w=workout(a)
    r=client.get('/v1/analytics/detail',headers=a).json();assert r['summary']['attempts']==10 and r['summary']['made']==7
    ratings={x['skill']:x for x in r['ratings']};assert ratings['Free Throw']['rating']==56 and ratings['Agility']['rating'] is None
    assert r['summary']['verified'] is False
    w['drill']['target']=1
    assert client.put('/v1/workouts/'+w['id'],headers=a,json={'revision':1,'workout':w}).status_code==200
    assert next(x for x in client.get('/v1/analytics/detail',headers=a).json()['ratings'] if x['skill']=='Free Throw')['rating'] is None
    assert client.get('/v1/analytics/detail',headers=b).json()['summary']['workouts']==0
    assert client.post('/v1/social/posts',headers=a,json={'workout_id':w['id'],'audience':'public'}).status_code==201
    assert client.get('/v1/account/export',headers=a).json()['social']['identity']['handle']==ab['handle']
    assert client.delete('/v1/account',headers=a).status_code==200
    assert client.get('/v1/social/feed',headers=b).json()==[]

def test_adult_profile_required_and_decline():
    _,session=create();h=header(session)
    assert client.put('/v1/social/me',headers=h,json={'handle':'not_ready','name':'Player'}).status_code==403
    a,aid,ab=player();b,bid,bb=player()
    assert client.put('/v1/social/follows/'+aid,headers=b).status_code==200
    assert client.put('/v1/social/requests/'+bid,headers=a,json={'accept':False}).status_code==200
    assert client.get('/v1/social/requests',headers=a).json()==[]
    assert client.get('/v1/social/connections',headers=b).json()['pending']==[]
