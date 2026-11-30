"""Battle creation time and five-minute invitation lifetime."""
from alembic import op
import sqlalchemy as sa
import time
revision='0004_battle_expiry'
down_revision='0003_teams'
branch_labels=None
depends_on=None

def upgrade():
    bind=op.get_bind(); columns={c['name'] for c in sa.inspect(bind).get_columns('battles')}
    # 0003 uses ORM metadata on fresh installations; it may already create the new column.
    if 'created' not in columns:
        op.add_column('battles',sa.Column('created',sa.BigInteger(),nullable=False,server_default='0'))
        op.create_index('ix_battles_created','battles',['created'])
    # Old pending invitations have no trustworthy creation time. Expire them, never grant extra time.
    bind.execute(sa.text("DELETE FROM battles WHERE status IN ('pending','declined','cancelled') AND NOT EXISTS (SELECT 1 FROM battle_entries WHERE battle_id=battles.id)"))
    bind.execute(sa.text('UPDATE battles SET created=COALESCE(accepted,:t)*1000 WHERE created=0'),{'t':int(time.time())})

def downgrade():
    with op.batch_alter_table('battles') as batch:
        batch.drop_index('ix_battles_created');batch.drop_column('created')
