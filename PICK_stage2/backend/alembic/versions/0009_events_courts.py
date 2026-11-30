from alembic import op
from app.events_models import PersonalPass, TeamPass, PridurocEntry, Court, CourtPresence
revision='0009_events_courts'
down_revision='0008_friends'
branch_labels=None
depends_on=None
MODELS=(PersonalPass,TeamPass,PridurocEntry,Court,CourtPresence)
def upgrade():
    for model in MODELS:model.__table__.create(op.get_bind())
def downgrade():
    for model in reversed(MODELS):model.__table__.drop(op.get_bind())
