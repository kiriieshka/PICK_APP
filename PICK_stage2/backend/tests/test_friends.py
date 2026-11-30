from test_api import client
from test_social import player, workout
from app.main import limits
import sqlalchemy as sa
from alembic.migration import MigrationContext
from alembic.operations import Operations

def test_mutual_friendship_and_revoke():
    limits.clear();a,aid,_=player();b,bid,_=player()
    pa=workout(a);pb=workout(b)
    for h,w in [(a,pa),(b,pb)]:
        assert client.post('/v1/social/posts',headers=h,json={'workout_id':w['id'],'audience':'followers'}).status_code==201
    def relation(h,id):return client.get('/v1/social/players/'+id,headers=h).json()['player']['relationship']
    def friends(h):return client.get('/v1/social/connections',headers=h).json()['friends']
    def feed(h):return client.get('/v1/social/feed?following_only=true',headers=h).json()
    assert client.put('/v1/social/follows/'+bid,headers=a).json()['relationship']=='pending'
    assert relation(b,aid)=='incoming'
    # A second send is NOT acceptance; an explicit response is required.
    assert client.put('/v1/social/follows/'+aid,headers=b).json()['relationship']=='incoming'
    assert friends(a)==friends(b)==[] and len(feed(a))==len(feed(b))==1
    assert client.put('/v1/social/requests/'+aid,headers=b,json={'accept':True}).status_code==200
    assert relation(a,bid)==relation(b,aid)=='following'
    assert [x['id'] for x in friends(a)]==[bid] and [x['id'] for x in friends(b)]==[aid]
    assert len(feed(a))==len(feed(b))==2
    assert client.put('/v1/social/requests/'+aid,headers=b,json={'accept':True}).status_code==200
    assert client.delete('/v1/social/follows/'+aid,headers=b).status_code==200
    assert friends(a)==friends(b)==[] and len(feed(a))==len(feed(b))==1
    assert relation(a,bid)==relation(b,aid)=='none'
    assert client.put('/v1/social/follows/'+aid,headers=b).status_code==200
    assert client.put('/v1/social/blocks/'+bid,headers=a).status_code==200
    assert client.get('/v1/social/players/'+aid,headers=b).status_code==404
    assert client.get('/v1/social/requests',headers=a).json()==[]

def test_migration_preserves_only_mutual_accepted():
    import runpy
    from pathlib import Path
    upgrade=runpy.run_path(str(Path(__file__).resolve().parents[1]/'alembic/versions/0008_friends.py'))['upgrade']
    engine=sa.create_engine('sqlite://')
    with engine.begin() as conn:
        conn.exec_driver_sql('CREATE TABLE follows (source TEXT,target TEXT,accepted BOOLEAN,PRIMARY KEY(source,target))')
        conn.exec_driver_sql("INSERT INTO follows VALUES ('a','b',1),('c','d',1),('d','c',1),('e','f',0),('g','h',1),('h','g',0)")
        with Operations.context(MigrationContext.configure(conn)):upgrade()
        data={(a,b):bool(v) for a,b,v in conn.exec_driver_sql('SELECT * FROM follows')}
        assert data=={('a','b'):False,('c','d'):True,('d','c'):True,('e','f'):False,('g','h'):False,('h','g'):False}
    engine.dispose()
