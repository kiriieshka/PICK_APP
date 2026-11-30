import 'dart:math' as math;
import 'package:uuid/uuid.dart';

String newId() => const Uuid().v4();
String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
String clock(int s) => '${(s ~/ 60).toString().padLeft(2,'0')}:${(s % 60).toString().padLeft(2,'0')}';
const skills = ['Three Point','Mid-Range','Free Throw','Finishing','Ball Handling','Agility'];
const visibilities = ['Private','Teammates & Followers Only','Public'];
Map<String,dynamic> obj(dynamic v) => Map<String,dynamic>.from(v as Map);
List<Map<String,dynamic>> objects(dynamic v) => (v as List? ?? []).map(obj).toList();
List<String> strings(dynamic v) => List<String>.from(v as List? ?? []);
class Drill {
  final String id,title,category,skill,difficulty,description,equipment;
  final int minutes,target; final bool premium;
  const Drill(this.id,this.title,this.category,this.skill,this.difficulty,this.minutes,this.target,this.description,{this.equipment='Basketball, hoop',this.premium=false});
  bool get shooting => ['Shooting','Finishing'].contains(category);
  Map<String,dynamic> toJson()=>{'id':id,'title':title,'category':category,'skill':skill,'difficulty':difficulty,'minutes':minutes,'target':target,'description':description,'equipment':equipment,'premium':premium};
  factory Drill.fromJson(Map<String,dynamic> j)=>Drill(j['id'],j['title'],j['category'],j['skill'],j['difficulty'],j['minutes'],j['target'],j['description'],equipment:j['equipment'],premium:j['premium']??false);
}
class Shot {
  final String id; final bool made; final DateTime time; final double? x,y;
  final String source;
  Shot({String? id,required this.made,DateTime? time,this.x,this.y,this.source='manual'}):id=id??newId(),time=time??DateTime.now();
  Map<String,dynamic> toJson()=>{'id':id,'made':made,'time':time.toIso8601String(),'x':x,'y':y,'source':source};
  factory Shot.fromJson(Map<String,dynamic> j)=>Shot(id:j['id'],made:j['made'],time:DateTime.parse(j['time']),x:(j['x'] as num?)?.toDouble(),y:(j['y'] as num?)?.toDouble(),source:j['source']??'manual');
  Shot flipped()=>Shot(id:id,made:!made,time:time,x:x,y:y,source:'manual_corrected');
}
class WorkoutResult {
  final String id,visibility; final Drill drill; final DateTime started;
  final int seconds,reps; final List<Shot> shots; final bool legacy;
  WorkoutResult({String? id,required this.drill,required this.started,required this.seconds,required this.reps,required List<Shot> shots,this.visibility='Private',this.legacy=false}):id=id??newId(),shots=List.unmodifiable(shots);
  int get attempts=>shots.length;
  int get made=>shots.where((s)=>s.made).length;
  int get missed=>attempts-made;
  double? get accuracy=>attempts==0?null:made/attempts;
  int? get bestStreak {if(legacy)return null;int best=0,current=0;for(final s in shots){current=s.made?current+1:0;best=math.max(best,current);}return best;}
  WorkoutResult update({List<Shot>? shots,String? visibility})=>WorkoutResult(id:id,drill:drill,started:started,seconds:seconds,reps:reps,shots:shots??this.shots,visibility:visibility??this.visibility,legacy:legacy);
  Map<String,dynamic> toJson()=>{'id':id,'drill':drill.toJson(),'started':started.toIso8601String(),'seconds':seconds,'reps':reps,'shots':shots.map((e)=>e.toJson()).toList(),'visibility':visibility,'legacy':legacy};
  factory WorkoutResult.fromJson(Map<String,dynamic> j)=>WorkoutResult(id:j['id'],drill:Drill.fromJson(obj(j['drill'])),started:DateTime.parse(j['started']),seconds:j['seconds'],reps:j['reps'],shots:objects(j['shots']).map(Shot.fromJson).toList(),visibility:j['visibility']??'Private',legacy:j['legacy']??false);
}
class PlayerProfile {
  final String id; String name,nickname,position,level,goals; int? age,height; String privacy; String? avatar;
  PlayerProfile({String? id,required this.name,this.nickname='',this.position='Guard',this.level='Beginner',this.goals='Improve my skills',this.age,this.height,this.privacy='Private',this.avatar}):id=id??newId();
  Map<String,dynamic> toJson()=>{'id':id,'name':name,'nickname':nickname,'position':position,'level':level,'goals':goals,'age':age,'height':height,'privacy':privacy,'avatar':avatar};
  factory PlayerProfile.fromJson(Map<String,dynamic> j)=>PlayerProfile(id:j['id'],name:j['name'],nickname:j['nickname']??'',position:j['position']??'Guard',level:j['level']??'Beginner',goals:j['goals']??'',age:j['age'],height:j['height'],privacy:j['privacy']??'Private',avatar:j['avatar'] as String?);
}
class ProfileData {
  final PlayerProfile profile; final List<WorkoutResult> workouts; final List<Drill> custom;
  final List<String> favorites,unlocked,claimedDays,notes; final List<Map<String,dynamic>> programs,posts,teams,battles,notifications,scout,outbox;
  final List<String> follows,blocked,challenges; final Map<String,bool> preferences;
  int coins; Map<String,dynamic>? draft;
  final Map<String,dynamic> cloud;
  ProfileData(this.profile,{this.coins=0,List<WorkoutResult>? workouts,List<Drill>? custom,List<String>? favorites,List<String>? unlocked,List<String>? claimedDays,List<String>? notes,List<Map<String,dynamic>>? programs,List<Map<String,dynamic>>? posts,List<Map<String,dynamic>>? teams,List<Map<String,dynamic>>? battles,List<Map<String,dynamic>>? notifications,List<Map<String,dynamic>>? scout,List<Map<String,dynamic>>? outbox,List<String>? follows,List<String>? blocked,List<String>? challenges,Map<String,bool>? preferences,Map<String,dynamic>? cloud,this.draft}):cloud=cloud??{},workouts=workouts??[],custom=custom??[],favorites=favorites??[],unlocked=unlocked??[],claimedDays=claimedDays??[],notes=notes??[],programs=programs??[],posts=posts??[],teams=teams??[],battles=battles??[],notifications=notifications??[],scout=scout??[],outbox=outbox??[],follows=follows??[],blocked=blocked??[],challenges=challenges??[],preferences=preferences??{'Voice':true,'Training':true,'Social':true,'Teams':true,'Competitions':true,'System':true};
  Map<String,dynamic> toJson()=>{'profile':profile.toJson(),'coins':coins,'workouts':workouts.map((w)=>w.toJson()).toList(),'custom':custom.map((d)=>d.toJson()).toList(),'favorites':favorites,'unlocked':unlocked,'claimedDays':claimedDays,'notes':notes,'programs':programs,'posts':posts,'teams':teams,'battles':battles,'notifications':notifications,'scout':scout,'outbox':outbox,'follows':follows,'blocked':blocked,'challenges':challenges,'preferences':preferences,'draft':draft,'cloud':cloud};
  factory ProfileData.fromJson(Map<String,dynamic> j)=>ProfileData(PlayerProfile.fromJson(obj(j['profile'])),coins:j['coins']??0,workouts:objects(j['workouts']).map(WorkoutResult.fromJson).toList(),custom:objects(j['custom']).map(Drill.fromJson).toList(),favorites:strings(j['favorites']),unlocked:strings(j['unlocked']),claimedDays:strings(j['claimedDays']),notes:strings(j['notes']),programs:objects(j['programs']),posts:objects(j['posts']),teams:objects(j['teams']),battles:objects(j['battles']),notifications:objects(j['notifications']),scout:objects(j['scout']),outbox:objects(j['outbox']),follows:strings(j['follows']),blocked:strings(j['blocked']),challenges:strings(j['challenges']),preferences:Map<String,bool>.from(j['preferences']??{}),draft:j['draft']==null?null:obj(j['draft']),cloud:obj(j['cloud']??{}));
}
class Analytics {
  final List<WorkoutResult> workouts;
  Analytics(Iterable<WorkoutResult> values):workouts=values.toList();
  int get attempts=>workouts.fold(0,(a,w)=>a+w.attempts);
  int get made=>workouts.fold(0,(a,w)=>a+w.made);
  int get seconds=>workouts.fold(0,(a,w)=>a+w.seconds);
  int get dribbles=>workouts.where((w)=>w.drill.category=='Ball Handling').fold(0,(a,w)=>a+w.reps);
  double? get accuracy=>attempts==0?null:made/attempts;
  String get percent=>accuracy==null?'—':'${(accuracy!*100).round()}%';
  int get bestStreak=>workouts.fold(0,(a,w)=>math.max(a,w.bestStreak??0));
  int get bestMade=>workouts.fold(0,(a,w)=>math.max(a,w.made));
  double? get bestAccuracy {final a=workouts.where((w)=>w.attempts>=10).map((w)=>w.accuracy!);return a.isEmpty?null:a.reduce(math.max);}
  Analytics bySkill(String skill)=>Analytics(workouts.where((w)=>w.drill.skill==skill));
  // Local training index, not a validated scouting or competitive rating.
  int? rating(String skill){final w=bySkill(skill).workouts;if(w.isEmpty)return null;final a=Analytics(w);final difficulty=w.map((r)=>{'Beginner':.4,'Intermediate':.7,'Advanced':1.0}[r.drill.difficulty]??.4).reduce((x,y)=>x+y)/w.length;final consistency=math.min(w.map((r)=>dayKey(r.started)).toSet().length/5,1.0);double performance;if(['Ball Handling','Agility'].contains(skill)){final valid=w.where((r)=>r.seconds>0&&r.reps>0).toList();if(valid.isEmpty)return null;performance=valid.map((r)=>math.min(r.reps/math.max(1,r.drill.target),1.0)*math.min(r.drill.minutes*60/r.seconds,1.0)).reduce((x,y)=>x+y)/valid.length;}else{if(a.attempts<10)return null;performance=a.accuracy!;}return (99*(.7*performance+.2*consistency+.1*difficulty)).round().clamp(0,99).toInt();}
  int get streak {final days=workouts.map((w)=>dayKey(w.started)).toSet();var d=DateTime.now();if(!days.contains(dayKey(d)))d=DateTime(d.year,d.month,d.day-1);var n=0;while(days.contains(dayKey(d))){n++;d=DateTime(d.year,d.month,d.day-1);}return n;}
}
