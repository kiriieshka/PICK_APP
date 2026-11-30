"""Add opt-in social identities, follows, blocks, result posts."""
from alembic import op
import sqlalchemy as sa
from app.social_models import SocialProfile, Follow, Block, Post
revision = '0002_social'
down_revision = '0001_core'
branch_labels = None
depends_on = None

def upgrade():
    for model in (SocialProfile, Follow, Block):
        model.__table__.create(op.get_bind())
    op.create_table('social_posts',
        sa.Column('id',sa.String(36),primary_key=True),
        sa.Column('author',sa.String(36),sa.ForeignKey('users.id',ondelete='CASCADE'),nullable=False),
        sa.Column('workout_id',sa.String(36),sa.ForeignKey('workouts.id',ondelete='CASCADE'),nullable=False),
        sa.Column('workout_revision',sa.Integer(),nullable=False),
        sa.Column('audience',sa.String(10),nullable=False),
        sa.Column('created',sa.Integer(),nullable=False),
        sa.UniqueConstraint('author','workout_id'),sa.CheckConstraint("audience IN ('followers', 'public')"))
    op.create_index('ix_social_posts_author','social_posts',['author'])
    op.create_index('ix_social_posts_created','social_posts',['created'])

def downgrade():
    for model in (Post, Block, Follow, SocialProfile):
        model.__table__.drop(op.get_bind())
