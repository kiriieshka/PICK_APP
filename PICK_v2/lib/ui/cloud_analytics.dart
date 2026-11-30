import 'package:flutter/material.dart';
import '../data/store.dart';
import '../domain/models.dart';
import '../services/cloud.dart';
import 'design.dart';

class CloudAnalyticsPage extends StatefulWidget {
  final AppStore store;
  const CloudAnalyticsPage(this.store,{super.key});
  @override State<CloudAnalyticsPage> createState()=>_CloudAnalyticsPageState();
}
class _CloudAnalyticsPageState extends State<CloudAnalyticsPage> {
  late final ProfileData player;
  late final PickCloud api;
  Map<String,dynamic>? report;
  String status='Loading…';
  bool busy=false;
  @override void initState(){super.initState();player=widget.store.data;api=PickCloud(player.profile.id);load();}
  Future<void> load()async{
    if(busy)return;setState((){busy=true;status='Loading…';});
    try{await api.load();if(widget.store.active!=player.profile.id||!api.signedIn||api.account!=player.cloud['account']||(player.profile.age??0)<18)throw CloudException(401,'Sign in to your linked adult account first.');final data=obj(await api.call('GET','/v1/analytics/detail'));if(mounted)setState((){report=data;status='Synced server results';});}
    catch(e){if(mounted)setState((){report=null;status=e.toString();});}
    finally{if(mounted)setState(()=>busy=false);}
  }
  String pct(dynamic x)=>x is num?'${(x*100).toStringAsFixed(1)}%':'—';
  @override Widget build(BuildContext c){final r=report;final summary=obj(r?['summary']??{});final records=obj(r?['records']??{});return PickPage('Server analytics',[
    subtitle(c,'Only uploaded workouts. Manual data, not verified AI or competitive results.'),gap(),PickText(status),if(busy)const LinearProgressIndicator(),OutlinedButton(onPressed:busy?null:load,child:const PickText('Refresh')),
    if(r!=null)...[section('Total effort'),Panel(child:Column(children:[Row(children:[metric('${summary['workouts']}','Workouts'),metric('${summary['made']}/${summary['attempts']}','Shots'),metric(pct(summary['accuracy']),'Accuracy')]),gap(),Row(children:[metric('${summary['seconds']}','Seconds'),metric('${summary['missed']}','Misses'),metric('${summary['best_streak']??'—'}','Streak')])])),
      section('Skill ratings'),for(final sk in objects(r['ratings']))...[
        Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Expanded(child:PickText(sk['skill'].toString(),style:const TextStyle(fontWeight:FontWeight.bold))),PickText('${sk['rating']??'—'} / 99')]),gap(),LinearProgressIndicator(value:((sk['rating']??0) as num).toDouble()/99,color:orange),gap(),subtitle(c,'${sk['samples']} catalog workouts • ${sk['made']}/${sk['attempts']} • ${pct(sk['accuracy'])}'),if(objects(sk['history']).isNotEmpty)ExpansionTile(tilePadding:EdgeInsets.zero,title:const PickText('Rating history'),children:[for(final day in objects(sk['history']).reversed)ListTile(title:PickText(day['date'].toString()),trailing:PickText('${day['rating']??'—'}'))])])),gap(8)],
      subtitle(c,r['method'].toString()),section('Personal records'),tile(c,Icons.emoji_events,'Best accuracy',pct(records['best_accuracy'])),tile(c,Icons.sports_basketball,'Most made shots','${records['most_made']}'),tile(c,Icons.bolt,'Best streak','${records['best_streak']??'—'}'),
      section('Recent training days'),for(final d in objects(r['days']).reversed)tile(c,Icons.calendar_today,d['date'].toString(),'${d['workouts']} workouts • ${d['made']}/${d['attempts']} • ${pct(d['accuracy'])}'),
      section('Server achievement progress'),for(final b in objects(r['achievements']))tile(c,b['earned']==true?Icons.emoji_events:Icons.lock_outline,b['name'].toString(),b['earned']==true?'Earned from current results':'Not earned')]
  ]);}
}
