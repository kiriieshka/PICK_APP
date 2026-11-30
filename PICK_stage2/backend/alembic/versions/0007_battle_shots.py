"""Configurable battle attempt count; preserve historical 10-shot duels."""
from alembic import op
import sqlalchemy as sa
revision='0007_battle_shots'
down_revision='0006_post_details'
branch_labels=None
depends_on=None

def upgrade():
    if 'shot_count' not in {c['name'] for c in sa.inspect(op.get_bind()).get_columns('battles')}:
        op.execute('ALTER TABLE battles ADD COLUMN shot_count INTEGER NOT NULL DEFAULT 10 CONSTRAINT ck_battle_shot_count CHECK (shot_count BETWEEN 5 AND 200)')

def downgrade():
    raise RuntimeError('Restore the pre-upgrade database backup to downgrade without data loss.')
