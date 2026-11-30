from collections import defaultdict
from math import floor
from .rating_catalog import CATALOG
SKILLS = ('Three Point','Mid-Range','Free Throw','Finishing','Ball Handling','Agility')
DIFFICULTY = {'Beginner': .4, 'Intermediate': .7, 'Advanced': 1.0}

def summarize(rows):
    attempts=sum(w.attempts for w in rows); made=sum(w.made for w in rows)
    return dict(workouts=len(rows),seconds=sum(w.seconds for w in rows),attempts=attempts,made=made,missed=attempts-made,accuracy=made/attempts if attempts else None,best_streak=max((w.best_streak for w in rows if w.best_streak is not None),default=None),verified=False)

def index(skill, rows):
    if not rows:return None
    if skill in ('Ball Handling','Agility'):
        valid=[(w,d) for w,d in rows if w.seconds>0 and w.reps>0]
        if not valid:return None
        performance=sum(min(w.reps/d['target'],1)*min(d['minutes']*60/w.seconds,1) for w,d in valid)/len(valid)
        rows=valid
    else:
        count=sum(w.attempts for w,d in rows)
        if count<10:return None
        performance=sum(w.made for w,d in rows)/count
    difficulty=sum(DIFFICULTY[d['difficulty']] for w,d in rows)/len(rows)
    consistency=min(len({w.started[:10] for w,d in rows})/5,1)
    return min(99,max(0,floor(99*(.7*performance+.2*consistency+.1*difficulty)+.5)))

def report(rows):
    grouped=defaultdict(list); days=defaultdict(list)
    for w in rows:
        days[w.started[:10]].append(w)
        drill=w.data.get('drill',{}); ref=CATALOG.get(drill.get('id'))
        if ref and all(drill.get(k)==ref[k] for k in ('skill','category','difficulty','minutes','target')) and not w.data.get('legacy'):
            grouped[ref['skill']].append((w,ref))
    ratings=[]
    for skill in SKILLS:
        g=sorted(grouped[skill],key=lambda a:(a[0].started,a[0].id))
        ratings.append(dict(skill=skill,rating=index(skill,g),samples=len(g),**summarize([w for w,d in g]),history=[dict(date=day,rating=index(skill,[(w,d) for w,d in g if w.started[:10]<=day])) for day in sorted({w.started[:10] for w,d in g})[-30:]]))
    total=summarize(rows)
    badges=[dict(id='first_workout',name='First workout',earned=bool(rows)),dict(id='hundred_made',name='100 made shots',earned=total['made']>=100),dict(id='ten_streak',name='10 in a row',earned=(total['best_streak'] or 0)>=10)]
    return dict(summary=total,ratings=ratings,days=[dict(date=day,**summarize(days[day])) for day in sorted(days)[-30:]],records=dict(best_accuracy=max((w.made/w.attempts for w in rows if w.attempts>=10),default=None),most_made=max((w.made for w in rows),default=0),best_streak=total['best_streak']),achievements=badges,method='Training index v1: manual, unverified; performance 70%, consistency 20%, difficulty 10%; UTC days; catalog drills only; minimum 10 shooting attempts; repetition pace is not measured physical speed.')
