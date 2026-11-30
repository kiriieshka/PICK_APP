from test_social import player, workout
from test_api import client
from app.main import limits

def test_detail_opt_in_and_visibility():
    limits.clear()
    a,aid,_=player();b,bid,_=player();w=workout(a)
    w['shots'][0].update(x=.25,y=.75)
    assert client.put('/v1/workouts/'+w['id'],headers=a,json={'revision':1,'workout':w}).status_code==200
    body={'workout_id':w['id'],'audience':'followers'}
    r=client.post('/v1/social/posts',headers=a,json=body);assert r.status_code==201,r.text
    url='/v1/social/posts/'+r.json()['id']+'/detail'
    assert client.get(url,headers=b).status_code==404
    assert client.get(url,headers=a).json()['shots']==[{'made':True,'x':.25,'y':.75}]
    assert client.put('/v1/social/follows/'+aid,headers=b).status_code==200
    assert client.put('/v1/social/requests/'+bid,headers=a,json={'accept':True}).status_code==200
    old=client.get(url,headers=b).json();assert old['details_available'] is False and 'shots' not in old
    assert client.post('/v1/social/posts',headers=a,json=body|{'share_details':True}).status_code==201
    detail=client.get(url,headers=b).json();assert detail['shots']==[{'made':True,'x':.25,'y':.75}] and detail['missed']==3 and detail['best_streak']==7
    assert 'time' not in detail['shots'][0] and 'id' not in detail['shots'][0]
    assert client.post('/v1/social/posts',headers=a,json=body).status_code==201
    assert 'shots' not in client.get(url,headers=b).json()
    assert client.put('/v1/social/blocks/'+bid,headers=a).status_code==200
    assert client.get(url,headers=b).status_code==404
