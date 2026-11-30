import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/models.dart';
import '../domain/catalog.dart';
abstract class Repository {
  Future<Map<String,dynamic>> load();
  Future<void> save(Map<String,dynamic> snapshot);
}
class MemoryRepository implements Repository {
  Map<String,dynamic> state;
  MemoryRepository([Map<String,dynamic>? initial]):state=initial??{};
  @override Future<Map<String,dynamic>> load() async=>obj(jsonDecode(jsonEncode(state)));
  @override Future<void> save(Map<String,dynamic> snapshot) async {state=obj(jsonDecode(jsonEncode(snapshot)));}
}
class LocalRepository implements Repository {
  final File file;
  LocalRepository(this.file);
  static Future<LocalRepository> open() async {final dir=await getApplicationSupportDirectory();return LocalRepository(File('${dir.path}/pick-v2.json'));}
  @override Future<Map<String,dynamic>> load() async {
    final backup=File('${file.path}.bak');
    if(await file.exists()){try{return obj(jsonDecode(await file.readAsString()));}catch(_){if(await backup.exists())return obj(jsonDecode(await backup.readAsString()));rethrow;}}
    if(await backup.exists())return obj(jsonDecode(await backup.readAsString()));
    final old=await SharedPreferences.getInstance();
    if(!old.containsKey('workouts')&&!old.containsKey('name'))return {};
    final data=ProfileData(PlayerProfile(name:old.getString('name')??'Player'),coins:old.getInt('coins')??0,unlocked:old.getStringList('unlocked')??[],claimedDays:old.getStringList('claimedDays')??[],notes:old.getStringList('posts')??[]);
    for(final j in objects(jsonDecode(old.getString('workouts')??'[]'))){final title=j['title'] as String;final skill=j['skill'] as String;final attempts=j['attempts'] as int;final made=j['made'] as int;final d=catalog.firstWhere((d)=>d.title==title,orElse:()=>Drill(newId(),title,attempts>0?'Shooting':skill,skill,'Beginner',5,10,'Imported from PICK v1'));final date=DateTime.parse(j['date']);data.workouts.add(WorkoutResult(drill:d,started:date,seconds:j['seconds'],reps:j['reps'],shots:List.generate(attempts,(i)=>Shot(made:i<made,time:date,source:'legacy_aggregate')),legacy:true));}
    final state={'version':2,'active':data.profile.id,'theme':old.getString('theme')??'system','tab':0,'profiles':[data.toJson()]};await save(state);return state;
  }
  @override Future<void> save(Map<String,dynamic> snapshot) async {
    await file.parent.create(recursive:true);final temp=File('${file.path}.tmp');await temp.writeAsString(jsonEncode(snapshot),flush:true);
    if(await file.exists()){try{jsonDecode(await file.readAsString());final previous=obj(jsonDecode(await file.readAsString()));final currentIds=objects(snapshot['profiles']).map((p)=>obj(p['profile'])['id']).toSet();final previousIds=objects(previous['profiles']).map((p)=>obj(p['profile'])['id']).toSet();if(previousIds.difference(currentIds).isEmpty){await file.copy('${file.path}.bak');}else{final backup=File('${file.path}.bak');if(await backup.exists())await backup.delete();}}catch(_){/* Keep previous valid backup. */}}
    await temp.rename(file.path);
  }
}
