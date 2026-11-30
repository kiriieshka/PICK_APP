import base64, io
from PIL import Image
from test_api import client
from test_social import player
from app.main import limits
from app.db import Session
from app.events_models import PersonalPass, TeamPass, CourtPresence, Court, PridurocEntry
from app.security import now
from app.models import User
from sqlalchemy import select

def test_priduroc_subscription_isolation_and_owner(monkeypatch):
    monkeypatch.setenv('PICK_DEV_ENTITLEMENTS','1');limits.clear()
    a,aid,_=player();b,bid,_=player()
    def reg(h,c,tid=None):return client.post('/v1/priduroc/registrations',headers=h,json={'category':c,**({'team_id':tid} if tid else {})})
    assert reg(a,'1v1').status_code==403
    assert client.post('/v1/passes/personal/test',headers=a).json()['active']
    r=reg(a,'1v1');assert r.status_code==201,r.text
    assert reg(a,'1v1').json()['id']==r.json()['id']
    assert reg(a,'3v3').status_code==201
    assert reg(b,'1v1').status_code==403
    t=client.post('/v1/teams',headers=a,json={'name':'Priduroc test'}).json();tid=t['id'];p='/v1/teams/'+tid
    assert reg(a,'5v5',tid).status_code==403
    assert client.post(p+'/invites',headers=a,json={'user_id':bid,'role':'player'}).status_code==201
    assert client.put(p+'/invite',headers=b,json={'accept':True}).status_code==200
    assert client.post(p+'/pass/test',headers=b).status_code==403
    assert client.put(p+'/members/'+bid,headers=a,json={'role':'admin'}).status_code==200
    assert client.post(p+'/pass/test',headers=b).status_code==403
    assert client.post(p+'/pass/test',headers=a).json()['active']
    assert client.get(p+'/pass',headers=b).json()['can_manage'] is False
    assert reg(b,'5v5',tid).status_code==403
    assert reg(a,'5v5',tid).status_code==201
    assert len(client.get('/v1/priduroc',headers=a).json()['entries'])==3
    assert client.delete('/v1/priduroc/registrations/'+r.json()['id'],headers=b).status_code==404
    with Session() as s:
        s.get(PersonalPass,aid).expires=now()-1;s.commit()
    assert reg(a,'1v1').status_code==403
    assert any(e['category']=='1v1' and not e['eligible'] for e in client.get('/v1/priduroc',headers=a).json()['entries'])
    monkeypatch.setenv('PICK_DEV_ENTITLEMENTS','0')
    assert client.post('/v1/passes/personal/test',headers=a).status_code==403
    assert client.get(p+'/pass',headers=a).json()['active'] is False

def test_courts_permissions_counts_expiry_and_privacy(monkeypatch):
    limits.clear();a,aid,_=player();b,bid,_=player();c,cid,_=player()
    with Session() as s:email=s.get(User,aid).email
    monkeypatch.setenv('PICK_ADMIN_EMAILS',email)
    buf=io.BytesIO();Image.new('RGB',(90,60),'orange').save(buf,'PNG')
    img=base64.b64encode(buf.getvalue()).decode();body={'name':'Test court','address':'Test public address','lat':60.0,'lon':25.0,'photo':img}
    assert client.get('/v1/courts/access',headers=a).json()['admin']
    assert not client.get('/v1/courts/access',headers=b).json()['admin']
    assert client.post('/v1/courts',headers=b,json=body).status_code==403
    assert client.post('/v1/courts',headers=a,json=body|{'photo':'AAAA'}).status_code==422
    r=client.post('/v1/courts',headers=a,json=body);assert r.status_code==201,r.text
    court=r.json()['id'];other=client.post('/v1/courts',headers=a,json=body|{'name':'Far court','lat':61}).json()['id']
    def count():
        data=client.post('/v1/courts/search',headers=c,json={'position':{'lat':60,'lon':25}}).json()['items'];assert data[0]['id']==court and data[0]['distance_m']==0;assert set(data[0])=={'id','name','address','lat','lon','players','distance_m'};return data[0]['players']
    pos={'lat':60.,'lon':25.,'accuracy':10.,'consent':True}
    assert count()==0
    assert client.put('/v1/courts/presence',headers=b,json=pos|{'consent':False}).status_code==422
    assert client.put('/v1/courts/presence',headers=b,json=pos).json()['court_id']==court
    assert client.put('/v1/courts/presence',headers=b,json=pos).json()['court_id']==court
    assert count()==1
    assert client.put('/v1/courts/presence',headers=c,json=pos).json()['court_id']==court
    assert count()==2
    assert client.put('/v1/courts/presence',headers=c,json=pos|{'accuracy':100}).json()['court_id'] is None
    assert count()==1
    assert client.put('/v1/courts/presence',headers=c,json=pos|{'lat':61.}).json()['court_id']==other
    assert client.put('/v1/courts/presence',headers=c,json=pos|{'lat':63.}).json()['court_id'] is None
    with Session() as s:
        presence=s.get(CourtPresence,bid);assert set(presence.__table__.columns.keys())=={'user_id','court_id','expires'};presence.expires=now()-1;s.commit()
    assert count()==0
    assert client.put('/v1/courts/presence',headers=b,json=pos).status_code==200
    assert client.delete('/v1/courts/presence',headers=b).json()['cleared']
    assert count()==0
    photo=client.get('/v1/courts/'+court+'/photo',headers=c).json()['photo'];assert Image.open(io.BytesIO(base64.b64decode(photo))).format=='JPEG'
    assert client.delete('/v1/courts/'+court,headers=b).status_code==403
    assert client.delete('/v1/courts/'+court,headers=a).status_code==200
    assert client.delete('/v1/courts/'+other,headers=a).status_code==200
