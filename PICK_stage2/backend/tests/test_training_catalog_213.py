from types import SimpleNamespace
from app.rating_catalog import CATALOG
from app.analytics_v2 import report


def test_new_training_catalog_rating():
    expected = {'form_line','corner_three','pound','hesitation','eurostep','power_finish','weak_finish','lateral_hop','closeout','ordered_reaction','mirror','color_cue','high_knees','squat','pushup','dead_bug','mountain'}
    assert len(CATALOG) == 53
    assert expected <= CATALOG.keys()
    rows = []
    for i, key in enumerate(sorted(expected)):
        d = CATALOG[key]
        shooting = d['category'] in ('Shooting', 'Finishing')
        rows.append(SimpleNamespace(id=str(i),started='2026-01-01T10:00:00Z',attempts=20 if shooting else 0,made=10 if shooting else 0,reps=0 if shooting else d['target'],seconds=d['minutes']*60,best_streak=3 if shooting else None,data={'drill': {'id':key,**d}}))
    r = report(rows)
    assert r['summary']['workouts'] == 17
    assert sum(x['samples'] for x in r['ratings']) == 17
    assert any(x['skill']=='Finishing' and x['rating'] is not None for x in r['ratings'])
    assert any(x['skill']=='Agility' and x['rating'] is not None for x in r['ratings'])
    rows[0].data['drill']['target'] += 1
    assert sum(x['samples'] for x in report(rows)['ratings']) == 16
