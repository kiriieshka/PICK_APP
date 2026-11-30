"""Explicit opt-in to sharing detailed shot results."""
from alembic import op
import sqlalchemy as sa
revision='0006_post_details'
down_revision='0005_team_chat'
branch_labels=None
depends_on=None

def upgrade():
    op.add_column('social_posts',sa.Column('share_details',sa.Boolean(),nullable=False,server_default=sa.false()))

def downgrade():
    op.drop_column('social_posts','share_details')
