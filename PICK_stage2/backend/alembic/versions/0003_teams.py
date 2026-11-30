"""Teams and unverified practice battles."""
from alembic import op
from app.team_models import Team, Member, Invite, Battle, BattleEntry
revision='0003_teams'
down_revision='0002_social'
branch_labels=None
depends_on=None

def upgrade():
    for model in (Team,Member,Invite,Battle,BattleEntry):model.__table__.create(op.get_bind())

def downgrade():
    for model in (BattleEntry,Battle,Invite,Member,Team):model.__table__.drop(op.get_bind())
