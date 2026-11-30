import hashlib, secrets, time, uuid, os, json, smtplib
from email.message import EmailMessage
from pathlib import Path
from argon2 import PasswordHasher
from argon2.exceptions import VerificationError, InvalidHashError
from sqlalchemy import select, update
from .models import LoginSession, EmailToken, Audit
ph=PasswordHasher(time_cost=3,memory_cost=65536,parallelism=2)
DUMMY=ph.hash('not-a-real-password')
def now(): return int(time.time())
def uid(): return str(uuid.uuid4())
def digest(s): return hashlib.sha256(s.encode()).hexdigest()
def secret(): return secrets.token_urlsafe(48)
def check(password, hashed):
    try: return ph.verify(hashed or DUMMY,password)
    except (VerificationError,InvalidHashError): return False

def audit(db,user_id,action): db.add(Audit(id=uid(),user_id=user_id,action=action,created=now()))
def revoke_family(db,family): db.execute(update(LoginSession).where(LoginSession.family==family).values(revoked=True))
def issue_session(db,user_id,family=None,deadline=None):
    access,refresh=secret(),secret(); t=now()
    s=LoginSession(id=uid(),user_id=user_id,family=family or uid(),access_hash=digest(access),refresh_hash=digest(refresh),access_until=t+900,refresh_until=deadline or t+30*86400,created=t,revoked=False,rotated=False)
    db.add(s)
    return {'access_token':access,'refresh_token':refresh,'expires_in':900,'user_id':user_id,'session_id':s.id}

def email_token(db,user,purpose):
    db.execute(update(EmailToken).where(EmailToken.user_id==user.id,EmailToken.purpose==purpose).values(used=True))
    token=secret(); db.add(EmailToken(token_hash=digest(token),user_id=user.id,purpose=purpose,expires=now()+3600,used=False))
    return token

def deliver(email,purpose,token):
    # Development-only file mailbox; never print secrets in API response or logs.
    if os.getenv('PICK_DEV_MAIL')=='1':
        folder=Path(os.getenv('PICK_MAIL_DIR','dev-mail')); folder.mkdir(mode=0o700,parents=True,exist_ok=True)
        path=folder/(uid()+'.json'); fd=os.open(path,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600)
        with os.fdopen(fd,'w') as f: json.dump({'email':email,'purpose':purpose,'token':token},f)
        return
    msg=EmailMessage(); msg['Subject']='PICK '+purpose; msg['From']=os.environ['SMTP_FROM']; msg['To']=email; msg.set_content('Your PICK token (expires in one hour):\n'+token)
    with smtplib.SMTP_SSL(os.environ['SMTP_HOST'],int(os.getenv('SMTP_PORT','465')),timeout=15) as smtp:
        smtp.login(os.environ['SMTP_USER'],os.environ['SMTP_PASSWORD']); smtp.send_message(msg)
