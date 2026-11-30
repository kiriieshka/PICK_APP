"""Require mutual friendship consent; do not grant new access by migration."""
from alembic import op
import sqlalchemy as sa
revision='0008_friends'
down_revision='0007_battle_shots'
branch_labels=None
depends_on=None

def upgrade():
    conn=op.get_bind()
    follows=sa.table('follows',sa.column('source',sa.String),sa.column('target',sa.String),sa.column('accepted',sa.Boolean))
    rows=conn.execute(sa.select(follows.c.source,follows.c.target,follows.c.accepted)).all()
    accepted={(a,b) for a,b,ok in rows if ok}
    for a,b in accepted:
        if (b,a) not in accepted:
            conn.execute(follows.update().where(follows.c.source==a,follows.c.target==b).values(accepted=False))

def downgrade():
    raise RuntimeError('Restore the pre-upgrade backup to recover original relationship consent.')
