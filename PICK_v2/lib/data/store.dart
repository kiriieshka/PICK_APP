import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../domain/models.dart';
import '../domain/catalog.dart';
import 'repository.dart';
class AppStore extends ChangeNotifier {
  final Repository repository;
  final List<ProfileData> profiles=[];String? active;ThemeMode theme=ThemeMode.system;String language="en";int tab=0;String? saveError;Future<void> _queue=Future.value();
  AppStore(this.repository);
  Future<void> load() async {final j=await repository.load();profiles.addAll(objects(j['profiles']).map(ProfileData.fromJson));active=j['active'];if(!profiles.any((p)=>p.profile.id==active))active=null;theme=ThemeMode.values.firstWhere((v)=>v.name==j['theme'],orElse:()=>ThemeMode.system);language=['en','ru','system'].contains(j['language'])?j['language'] as String:'en';tab=(j['tab'] as int? ?? 0).clamp(0,4).toInt();}
  ProfileData get data=>profiles.firstWhere((p)=>p.profile.id==active);
  PlayerProfile get profile=>data.profile;
  Analytics get stats=>Analytics(data.workouts);
  List<Drill> get drills=>[...catalog,...data.custom];
  Map<String,dynamic> snapshot()=>{'version':2,'active':active,'theme':theme.name,'language':language,'tab':tab,'profiles':profiles.map((p)=>p.toJson()).toList()};
  Future<void> persist(){final snap=obj(jsonDecode(jsonEncode(snapshot())));_queue=_queue.catchError((Object _){}).then((_) async{try{await repository.save(snap);if(saveError!=null){saveError=null;notifyListeners();}}catch(e){saveError='Local save failed. Retry before closing.';notifyListeners();rethrow;}});return _queue;}
  Future<void> persistCloud(){notifyListeners();return persist();}
  void changed(){notifyListeners();unawaited(persist().catchError((Object _){}));}
  void createProfile(PlayerProfile p){profiles.add(ProfileData(p));active=p.id;tab=0;changed();}
  void switchProfile(String id){if(profiles.any((p)=>p.profile.id==id)){active=id;tab=0;changed();}}
  void signOut(){active=null;changed();}
  void deleteProfile(){profiles.removeWhere((p)=>p.profile.id==active);active=null;changed();}
  void setLanguage(String value){if(['en','ru','system'].contains(value)&&language!=value){language=value;changed();}}
  void setTheme(ThemeMode value){theme=value;changed();}
  void setTab(int value){if(tab!=value){tab=value;changed();}}
  void toggleFavorite(String id){if(!data.favorites.remove(id))data.favorites.add(id);changed();}
  Drill? findDrill(String id){for(final d in drills){if(d.id==id)return d;}return null;}
  int get todayMade=>data.workouts.where((w)=>dayKey(w.started)==dayKey(DateTime.now())).fold(0,(a,w)=>a+w.made);
  Drill get recommendation {final copy=catalog.where((d)=>!d.premium).toList();copy.sort((a,b)=>data.workouts.where((w)=>w.drill.skill==a.skill).length.compareTo(data.workouts.where((w)=>w.drill.skill==b.skill).length));return copy.first;}
  void queue(String entity,String id,String action){data.outbox.add({'operationId':newId(),'entity':entity,'id':id,'action':action,'at':DateTime.now().toIso8601String()});}
  void notice(String text){data.notifications.insert(0,{'id':newId(),'text':text,'read':false,'at':DateTime.now().toIso8601String()});}
  Future<int> finish(WorkoutResult w) async {if(data.workouts.any((r)=>r.id==w.id)){await persist();return 0;}data.workouts.insert(0,w);data.draft=null;int bonus=10;final today=dayKey(DateTime.now());if(todayMade>=10&&!data.claimedDays.contains(today)){data.claimedDays.add(today);bonus+=50;notice('Daily challenge completed! +50 coins');}data.coins+=bonus;queue('workout',w.id,'upsert');notice('Workout saved: ${w.drill.title}');notifyListeners();await persist();return bonus;}
  void updateWorkout(WorkoutResult w){final i=data.workouts.indexWhere((r)=>r.id==w.id);if(i<0)return;data.workouts[i]=w;queue('workout',w.id,'upsert');changed();}
  void deleteWorkout(String id){data.workouts.removeWhere((w)=>w.id==id);data.posts.removeWhere((p)=>p['workoutId']==id);queue('workout',id,'delete');changed();}
  bool redeem(String id,int price){if(data.unlocked.contains(id)||data.coins<price)return false;data.coins-=price;data.unlocked.add(id);changed();return true;}
  void saveDraft(Map<String,dynamic>? draft){data.draft=draft;changed();}
}
