"""Private team text messages."""
from alembic import op
import sqlalchemy as sa
revision='0005_team_chat'
down_revision='0004_battle_expiry'
branch_labels=None
depends_on=None

def upgrade():
    op.create_table('team_messages',sa.Column('id',sa.Integer(),primary_key=True,autoincrement=True),sa.Column('team_id',sa.String(36),sa.ForeignKey('teams.id',ondelete='CASCADE'),nullable=False),sa.Column('author',sa.String(36),sa.ForeignKey('users.id',ondelete='CASCADE'),nullable=False),sa.Column('client_id',sa.String(36),nullable=False),sa.Column('text',sa.String(1000),nullable=False),sa.Column('created',sa.BigInteger(),nullable=False),sa.UniqueConstraint('author','client_id'),sqlite_autoincrement=True)
    op.create_index('ix_team_messages_author','team_messages',['author'])
    op.create_index('ix_team_messages_team_id_id','team_messages',['team_id','id'])

def downgrade():op.drop_table('team_messages')
