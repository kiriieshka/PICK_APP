import 'dart:async';
import 'package:flutter/material.dart';
import '../data/store.dart';
import '../domain/models.dart';
import '../services/cloud.dart';
import 'design.dart';
import 'social_style.dart';
import 'training.dart';
import 'team_chat.dart';
import 'sport_poster.dart';
import 'priduroc.dart';

/// Real accounts only. The local practice pages remain independently available.
class OnlinePlayPage extends StatefulWidget {
  final AppStore store;
  final bool teams;
  final List<Widget> extra;
  const OnlinePlayPage(this.store,{super.key,required this.teams,this.extra=const []});
  @override State<OnlinePlayPage> createState()=>_OnlinePlayState();
}
class _OnlinePlayState extends State<OnlinePlayPage> {
  late final ProfileData player;
  late final PickCloud api;
  final search=TextEditingController();
  bool busy=true,ready=false,polling=false;
  Timer? battleTimer; int ticks=0, generation=0;
  final deadlines=<String,DateTime>{};
  String status='Loading…',role='player',drill='daily';
  String? teamId,opponent;
  int shotCount=10;
  int goal(Map<String,dynamic> b)=>(b['shot_count'] as num? ?? 10).toInt();
  List<Map<String,dynamic>> teams=[],invites=[],people=[],battles=[],analytics=[],workouts=[];
  Map<String,dynamic>? team;
  @override void initState(){super.initState();player=widget.store.data;api=PickCloud(player.profile.id);load();if(!widget.teams)battleTimer=Timer.periodic(const Duration(seconds:1),(_)=>tick());}
  @override void dispose(){battleTimer?.cancel();search.dispose();super.dispose();}
  bool get attached=>widget.store.active==player.profile.id&&widget.store.profiles.contains(player);
  Future<void> check() async {await api.load();if(!attached||(player.profile.age??0)<18||!api.signedIn||api.account!=player.cloud['account'])throw CloudException(401,'Sign in to your adult account in Settings first.');}
  Future<void> load()async{try{await check();await refresh();ready=true;status='';}catch(e){status=e.toString();ready=false;}finally{if(mounted)setState(()=>busy=false);}}
  Future<void> refresh()async{
    if(widget.teams){teams=objects(await api.call('GET','/v1/teams'));invites=objects(await api.call('GET','/v1/teams/invites'));
      if(!teams.any((t)=>t['id']==teamId))teamId=null;
      team=teamId==null?null:obj(await api.call('GET','/v1/teams/$teamId'));
      analytics=team!=null&&['owner','admin','coach'].contains(team!['role'])?objects(await api.call('GET','/v1/teams/$teamId/analytics')):[];
    }else{updateBattles(objects(await api.call('GET','/v1/battles')));workouts=(await api.workouts()).where((w)=>w['deleted']!=true).toList();}
  }
  Future<void> run(Future<void> Function() fn)async{if(busy)return;generation++;setState((){busy=true;status='';});try{await check();await fn();ready=true;}catch(e){status=e.toString();if(!widget.teams&&e is CloudException&&[404,409,410].contains(e.status)){try{await refresh();}catch(_){}}if(e is CloudException&&(e.status==401||e.status==403)){ready=false;teams=[];invites=[];team=null;battles=[];people=[];analytics=[];workouts=[];}}finally{if(mounted)setState(()=>busy=false);}}
  void updateBattles(List<Map<String,dynamic>> rows){
    final received=DateTime.now(); deadlines.clear();
    for(final b in rows){final exp=b['expires_at'];final server=b['server_time'];if(exp is num&&server is num){deadlines[b['id'].toString()]=received.add(Duration(milliseconds:(exp-server).toInt()));}}
    battles=rows.where((b)=>!['cancelled','declined','expired'].contains(b['status'])).toList();
    battles.sort((a,b)=>(b['created'] as num? ?? 0).compareTo(a['created'] as num? ?? 0));
  }
  int remaining(Map<String,dynamic> b){final end=deadlines[b['id'].toString()];if(end==null)return 0;final ms=end.difference(DateTime.now()).inMilliseconds;return ms<=0?0:(ms+999)~/1000;}
  Future<void> tick()async{
    if(!mounted||!ready||!attached||view!='list'||ModalRoute.of(context)?.isCurrent!=true)return;
    setState((){});if(++ticks%5!=0||busy||polling)return;
    polling=true;final gen=generation;
    try{await check();final rows=objects(await api.call('GET','/v1/battles'));if(mounted&&attached&&!busy&&generation==gen)setState(()=>updateBattles(rows));}
    catch(e){if(mounted&&!busy&&generation==gen&&e is CloudException&&[401,403].contains(e.status))setState((){ready=false;status=e.message;battles=[];});}
    finally{polling=false;}
  }
  List<Map<String,dynamic>> get visibleBattles=>battles.where((b)=>b['status']!='pending'||remaining(b)>0).toList();
  Future<void> change(String method,String path,{Map<String,dynamic>? body})async{await api.call(method,path,body:body);await refresh();}
  Widget action(String label,Future<void> Function() fn)=>OutlinedButton(onPressed:busy?null:()=>run(fn),child:PickText(label));
  String person(Map<String,dynamic> p)=>'${p['name']} (@${p['handle']})';
  Future<void> find()async{people=objects(await api.call('GET','/v1/social/players?q=${Uri.encodeQueryComponent(search.text.trim())}'));if(!people.any((p)=>p['id']==opponent))opponent=null;}
  Future<void> editTeam({Map<String,dynamic>? existing})async{
    final name=await ask(context,existing==null?'Create team':'Team name',initial:existing?['name']?.toString()??'');if(!mounted||name==null||name.trim().isEmpty)return;
    final desc=await ask(context,'Description (optional)',initial:existing?['description']?.toString()??'');if(!mounted)return;
    await run(()async{final r=obj(await api.call(existing==null?'POST':'PUT',existing==null?'/v1/teams':'/v1/teams/${existing['id']}',body:{'name':name.trim(),'description':desc??existing?['description']??''}));teamId=r['id'].toString();await refresh();view='detail';});
  }
  String view='list';
  void show(String next){setState(()=>view=next);}
  void back(){if(view=='invite'||view=='analytics'||view=='settings'){show('detail');}else{show('list');}}
  void begin(String next){setState((){view=next;opponent=null;people=[];search.clear();role='player';shotCount=10;});}
  Widget searchBox(BuildContext c,{Set<String> excluded=const {}})=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    TextField(controller:search,enabled:!busy,textInputAction:TextInputAction.search,onSubmitted:(_)=>run(find),decoration:InputDecoration(hintText:tr(c,'Player name or handle'),prefixIcon:const Icon(Icons.search_rounded),suffixIcon:IconButton(onPressed:busy?null:()=>run(find),icon:const Icon(Icons.arrow_forward_rounded)))),gap(10),socialButton('Find players',busy?null:()=>run(find)),gap(12),
    for(final p in people.where((p)=>!excluded.contains(p['id'].toString())))...[
      SocialCard(onTap:busy?null:()=>setState(()=>opponent=p['id'].toString()),child:Row(children:[SocialAvatar(p['name'].toString()),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(p['name'].toString(),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:16)),Text('@${p['handle']}',style:TextStyle(color:muted(c)))])),Icon(opponent==p['id'].toString()?Icons.check_circle:Icons.radio_button_unchecked,color:accentText(c))])),gap(8)],
  ]);
  Widget teamBanner(BuildContext c,Map<String,dynamic> t)=>Container(padding:const EdgeInsets.all(24),decoration:BoxDecoration(borderRadius:BorderRadius.circular(22),gradient:const LinearGradient(colors:[Color(0xFFFF7900),Color(0xFFD74400)])),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.shield_outlined,color:Colors.white,size:42),gap(16),Text(t['name'].toString(),style:const TextStyle(fontSize:30,color:Colors.white,fontWeight:FontWeight.w900)),gap(8),PickText('Your team',style:const TextStyle(color:Colors.white,fontSize:17)),if((t['description']??'').toString().isNotEmpty)...[gap(6),Text(t['description'].toString(),style:const TextStyle(color:Colors.white))]]));
  List<Widget> teamWidgets(BuildContext c){
    if(view=='detail'&&team!=null)return teamDetail(c,team!);
    if(view=='invite'&&team!=null)return inviteView(c,team!);
    if(view=='settings'&&team!=null)return settingsView(c,team!);
    if(view=='analytics'&&team!=null)return analyticsView(c);
    return [
      for(final t in teams)...[SocialCard(onTap:busy?null:()=>run(()async{teamId=t['id'].toString();await refresh();view='detail';}),child:Row(children:[const OrangeIcon(Icons.shield_outlined,size:48),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t['name'].toString(),style:const TextStyle(fontSize:20,fontWeight:FontWeight.w800)),PickText(roleLabel(t['role']),style:TextStyle(color:muted(c)))])),const Icon(Icons.chevron_right_rounded)])),gap(10)],
      if(teams.isEmpty)...[const SportPoster(team:true),gap(12),socialEmpty(c,Icons.groups_outlined,'No teams yet.','Create your team or accept an invitation.')],gap(),socialButton('Create team',busy?null:()=>editTeam(),icon:Icons.add_rounded),
      if(invites.isNotEmpty)...[section('Invitations'),for(final i in invites)Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[PickText('${i['name']} • ${i['role']}'),subtitle(c,'Invited by ${person(obj(i['sender']))}'),Wrap(spacing:8,children:[action('Accept',()=>change('PUT','/v1/teams/${i['team_id']}/invite',body:{'accept':true})),action('Decline',()=>change('PUT','/v1/teams/${i['team_id']}/invite',body:{'accept':false}))])]))],
      gap(18),...widget.extra,
    ];
  }
  List<Widget> teamDetail(BuildContext c,Map<String,dynamic> t){final id=t['id'];final mine=t['role'];final admin=['owner','admin'].contains(mine);return [
    teamBanner(c,t),gap(12),socialRow(c,Icons.workspace_premium_outlined,'Team subscription',onTap:busy?null:()=>open(c,PassPage(widget.store,teamId:t['id'].toString(),teamName:t['name'].toString()))),socialRow(c,Icons.forum_outlined,'Team chat',onTap:busy?null:()=>open(c,TeamChatPage(widget.store,t['id'].toString(),t['name'].toString()))),section('Roster'),
    for(final p in objects(t['members']))...[SocialCard(child:Row(children:[SocialAvatar(p['name'].toString(),active:p['id']==api.account),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(p['name'].toString(),style:const TextStyle(fontSize:17,fontWeight:FontWeight.w800)),PickText(roleLabel(p['role']),style:TextStyle(color:muted(c),fontSize:15))])),
      if(p['role']!='owner'&&(mine=='owner'||(mine=='admin'&&p['role']!='admin')))PopupMenuButton<String>(enabled:!busy,onSelected:(v)async{if(v=='remove'){if(await confirm(c,'Remove member?','This revokes access to the team.')&&mounted)await run(()=>change('DELETE','/v1/teams/$id/members/${p['id']}'));}else{await run(()=>change('PUT','/v1/teams/$id/members/${p['id']}',body:{'role':v}));}},itemBuilder:(_)=>[if(mine=='owner')for(final r in ['admin','coach','player'])if(r!=p['role'])PopupMenuItem(value:r,child:PickText(roleLabel(r))),const PopupMenuItem(value:'remove',child:PickText('Remove member'))])])),gap(10)],
    if(admin)socialButton('Invite player',busy?null:()=>begin('invite'),icon:Icons.person_add_alt_1),gap(10),
    if(['owner','admin','coach'].contains(mine))socialRow(c,Icons.insights_rounded,'Team analytics',onTap:busy?null:()=>show('analytics')),
    socialRow(c,Icons.settings_outlined,'Team settings',onTap:busy?null:()=>show('settings')),
  ];}
  List<Widget> inviteView(BuildContext c,Map<String,dynamic> t){final id=t['id'];final excluded=objects(t['members']).map((p)=>p['id'].toString()).toSet();return [
    subtitle(c,'Find a real PICK player by name or handle.'),gap(),searchBox(c,excluded:excluded),gap(),
    section('Role'),DropdownButtonFormField<String>(value:role,items:const [DropdownMenuItem(value:'player',child:PickText('Player')),DropdownMenuItem(value:'coach',child:PickText('Coach'))],onChanged:busy?null:(v)=>setState(()=>role=v??'player')),gap(18),
    socialButton('Send invitation',busy||opponent==null||excluded.contains(opponent)?null:()=>run(()async{await change('POST','/v1/teams/$id/invites',body:{'user_id':opponent,'role':role});view='detail';if(mounted)toast(context,'Invitation sent');})),
  ];}
  List<Widget> settingsView(BuildContext c,Map<String,dynamic> t){final id=t['id'];final mine=t['role'];return [
    if(['owner','admin'].contains(mine))socialRow(c,Icons.edit_outlined,'Edit team',onTap:busy?null:()=>editTeam(existing:t)),
    SocialCard(child:SwitchListTile(contentPadding:EdgeInsets.zero,title:const PickText('Share training summary with team staff'),subtitle:const PickText('Off by default. No video or raw shot coordinates.'),value:t['share']==true,onChanged:busy?null:(v)=>run(()=>change('PUT','/v1/teams/$id/share',body:{'share':v})))),gap(),
    OutlinedButton(onPressed:busy?null:()async{if(await confirm(c,mine=='owner'?'Delete team?':'Leave team?','Team access will be removed. Private workouts stay intact.')&&mounted)await run(()async{await change('DELETE',mine=='owner'?'/v1/teams/$id':'/v1/teams/$id/members/${api.account}');view='list';});},child:PickText(mine=='owner'?'Delete team':'Leave team')),
  ];}
  List<Widget> analyticsView(BuildContext c)=>[if(analytics.isEmpty)socialEmpty(c,Icons.insights_rounded,'No members have shared their statistics.','Players control access to their training summaries.'),for(final a in analytics)tile(c,Icons.bar_chart,person(obj(a['player'])),'${obj(a['summary'])['workouts']} ${tr(c,'Workouts')} • ${obj(a['summary'])['made']}/${obj(a['summary'])['attempts']} ${tr(c,'shots')} • ${tr(c,'Unverified')}')];
  List<Widget> battleWidgets(BuildContext c)=>view=='new'?[subtitle(c,'Choose a player, drill and attempt count.'),gap(6),subtitle(c,'Your opponent has 5 minutes to accept.'),gap(),searchBox(c),section('Workout'),DropdownButtonFormField<String>(value:drill,items:const [DropdownMenuItem(value:'daily',child:PickText('Daily shooting')),DropdownMenuItem(value:'free',child:PickText('Free throw')),DropdownMenuItem(value:'mid',child:PickText('Mid-range')),DropdownMenuItem(value:'three',child:PickText('Three-point'))],onChanged:busy?null:(v)=>setState(()=>drill=v??'daily')),gap(12),TextFormField(key:ValueKey(view),initialValue:'10',enabled:!busy,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:tr(c,'Attempts per player'),helperText:tr(c,'5–200 attempts')),onChanged:(v)=>setState(()=>shotCount=int.tryParse(v)??0)),gap(18),socialButton('Send battle invitation',busy||opponent==null||shotCount<5||shotCount>200?null:()=>run(()async{await change('POST','/v1/battles',body:{'opponent':opponent,'drill':drill,'shot_count':shotCount});view='list';}))]:[
    socialButton('Create battle',busy?null:()=>begin('new'),icon:Icons.add_rounded),section('My battles'),if(visibleBattles.isEmpty)socialEmpty(c,Icons.emoji_events_outlined,'No battles yet.','Invite a player to your first practice battle.'),for(final b in visibleBattles)...[battleCard(c,b),gap(12)],
  ];
  Widget battleScore(BuildContext c,Map<String,dynamic> b,List<Map<String,dynamic>> entries){
    Map<String,dynamic>? own,other;for(final e in entries){if(e['user_id']==api.account){own=e;}else{other=e;}}
    Widget side(String label,Map<String,dynamic>? e,bool active)=>Expanded(child:Column(children:[SocialAvatar(label,active:active,size:56),gap(8),PickText(label,textAlign:TextAlign.center,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:16)),gap(10),Text(e==null?'—':e['made'].toString(),style:TextStyle(fontSize:46,fontWeight:FontWeight.w900,color:active?accentText(c):Theme.of(c).colorScheme.onSurface)),Text(scorePercent(e),style:TextStyle(color:muted(c),fontSize:16))]));
    final completed=b['status']=='completed';final result=b['winner']=='draw'?'Draw':b['winner']==api.account?'YOU WIN!':'Opponent won';
    return Column(children:[Row(children:[const PickText('BATTLE',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900)),const SizedBox(width:10),Expanded(child:PickText(b['title'].toString(),textAlign:TextAlign.end,style:TextStyle(color:muted(c),fontWeight:FontWeight.w700)))]),gap(22),Row(crossAxisAlignment:CrossAxisAlignment.start,children:[side('You',own,true),Padding(padding:const EdgeInsets.only(top:60),child:Column(children:[Text('VS',style:TextStyle(color:muted(c),fontSize:24,fontWeight:FontWeight.w900)),gap(8),Text('${goal(b)} ${tr(c,'Shots')}',style:TextStyle(color:muted(c),fontSize:12))])),side('Opponent',other,false)]),gap(10),Text(person(obj(b['other'])),textAlign:TextAlign.center,style:TextStyle(color:muted(c))),gap(12),const Divider(),if(completed)...[gap(6),const Icon(Icons.emoji_events_outlined,color:gold,size:36),gap(6),PickText(result,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w900))]else if(b['status']=='pending')... [PickText(b['incoming']==true?'Incoming invitation':'Waiting for acceptance',style:const TextStyle(fontWeight:FontWeight.w800)),gap(6),Row(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.timer_outlined,color:accentText(c),size:18),const SizedBox(width:6),Text(clock(remaining(b)),style:TextStyle(color:accentText(c),fontSize:20,fontWeight:FontWeight.w900))])]else PickText(entries.any((e)=>e['user_id']==api.account)?'Waiting for opponent result':'Your turn to play',style:const TextStyle(fontWeight:FontWeight.w700)),gap(8),subtitle(c,'Unverified practice battle')]);
  }
  bool eligible(WorkoutResult w,Map<String,dynamic> b){
    final accepted=b['accepted'];final original=b['own_workout_id'];
    return accepted is num&&w.drill.id==b['drill']&&!w.legacy&&w.attempts==goal(b)&&w.seconds>0&&w.started.millisecondsSinceEpoch~/1000>=accepted&&(original==null||w.id==original);
  }
  List<WorkoutResult> candidates(Map<String,dynamic> b){
    final all=<String,WorkoutResult>{};
    for(final row in workouts){if(row['deleted']!=true){try{final w=WorkoutResult.fromJson(obj(row['workout']));all[w.id]=w;}catch(_){}}}
    for(final w in player.workouts){all[w.id]=w;}
    for(final o in player.outbox.where((o)=>o['action']=='delete'&&o['entity']=='workout')){all.remove(o['id']);}
    return all.values.where((w)=>eligible(w,b)).toList()..sort((a,b)=>b.started.compareTo(a.started));
  }
  Future<void> submitResult(Map<String,dynamic> b,WorkoutResult w)async{
    if(!eligible(w,b))throw CloudException(422,'Finish exactly ${goal(b)} attempts after accepting the battle.');
    final local=player.workouts.any((r)=>r.id==w.id);
    if(local){
      final revisions=Map<String,dynamic>.from(player.cloud['revisions'] as Map? ?? {});
      final ops=player.outbox.where((o)=>o['entity']=='workout'&&o['id']==w.id&&o['action']=='upsert').map((o)=>o['operationId']).toSet();
      final r=obj(await api.call('PUT','/v1/workouts/${w.id}',body:{'revision':revisions[w.id]??0,'workout':cloudWorkout(w)}));
      if(!attached)throw CloudException(401,'Session changed. Sign in again.');
      player.cloud['revisions']=revisions..[w.id]=r['revision'];
      player.outbox.removeWhere((o)=>ops.contains(o['operationId']));
      await widget.store.persistCloud();
    }
    await change('PUT','/v1/battles/${b['id']}/entry',body:{'workout_id':w.id});
    if(mounted)toast(context,'Battle result submitted');
  }
  Future<void> playBattle(Map<String,dynamic> b,Drill d)async{
    if(busy||!attached)return;
    if(player.draft!=null){if(!await confirm(context,'Replace unfinished workout?','Your existing draft will be discarded.'))return;}
    if(!mounted||!attached)return;
    widget.store.saveDraft(null);
    final id=await Navigator.of(context).push<String>(MaterialPageRoute(builder:(_)=>TrainingPage(widget.store,d,battleAttempts:goal(b))));
    if(!mounted||!attached||id==null)return;
    final found=player.workouts.where((w)=>w.id==id);if(found.isEmpty)return;
    await run(()=>submitResult(b,found.first));
  }
  Future<void> chooseResult(Map<String,dynamic> b)async{
    final rows=candidates(b);if(rows.isEmpty)return;
    final chosen=await showModalBottomSheet<WorkoutResult>(context:context,isScrollControlled:true,builder:(c)=>SafeArea(child:Padding(padding:const EdgeInsets.all(18),child:Column(mainAxisSize:MainAxisSize.min,children:[const PickText('Choose workout result',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800)),gap(12),Flexible(child:ListView(shrinkWrap:true,children:[for(final w in rows)ListTile(leading:const Icon(Icons.sports_basketball),title:Text('${w.made}/${w.attempts} • ${scorePercent({'made':w.made,'attempts':w.attempts})}'),subtitle:Text('${dayKey(w.started)} ${w.started.toLocal().hour.toString().padLeft(2,'0')}:${w.started.toLocal().minute.toString().padLeft(2,'0')}'),onTap:()=>Navigator.pop(c,w))]))]))));
    if(mounted&&chosen!=null)await run(()=>submitResult(b,chosen));
  }
  Widget secondaryBattle(BuildContext c,String label,VoidCallback? fn)=>OutlinedButton(onPressed:fn,style:OutlinedButton.styleFrom(foregroundColor:Theme.of(c).colorScheme.error,minimumSize:const Size(0,52),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14))),child:PickText(label,textAlign:TextAlign.center));
  Future<void> cancelBattle(Map<String,dynamic> b)async{if(await confirm(context,'Cancel battle?','This battle will disappear for both players.')&&mounted)await run(()=>change('DELETE','/v1/battles/${b['id']}'));}
  Widget battleCard(BuildContext c,Map<String,dynamic> b){
    final id=b['id'];final entries=objects(b['entries']);final submitted=entries.any((e)=>e['user_id']==api.account);final d=widget.store.findDrill(b['drill'].toString());final pending=b['status']=='pending';final accepted=b['status']=='accepted';final invalid=(b['invalid_entries'] as List? ?? []).contains(api.account);
    return SocialCard(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[battleScore(c,b,entries),gap(12),
      if(pending&&b['incoming']==true)Row(children:[Expanded(child:secondaryBattle(c,'Decline',busy?null:()=>run(()=>change('PUT','/v1/battles/$id/decision',body:{'accept':false})))),const SizedBox(width:10),Expanded(child:socialButton('Accept',busy?null:()=>run(()=>change('PUT','/v1/battles/$id/decision',body:{'accept':true})),icon:Icons.check_rounded))])
      else if(pending)secondaryBattle(c,'Cancel battle',busy?null:()=>cancelBattle(b)),
      if(accepted&&!submitted)...[
        if(invalid)subtitle(c,'Your score was corrected. Submit the original workout again.'),
        if(!invalid&&d!=null)socialButton('Start battle workout',busy?null:()=>playBattle(b,d),icon:Icons.play_arrow_rounded),
        if(candidates(b).isNotEmpty)...[gap(8),OutlinedButton.icon(onPressed:busy?null:()=>chooseResult(b),icon:const Icon(Icons.upload_rounded),label:const PickText('Submit saved result'))],
        gap(6),Text('${tr(c,'Attempts per player')}: ${goal(b)} • ${tr(c,'Submit saved result')}',style:TextStyle(color:muted(c),fontSize:12)),
      ],
      if(accepted)...[gap(8),secondaryBattle(c,'Cancel battle',busy?null:()=>cancelBattle(b))],
    ]));
  }
  String get title=>switch(view){'invite'=>'Invite player','analytics'=>'Team analytics','settings'=>'Team settings','new'=>'Create battle',_=>widget.teams?'Teams':'Battles'};
  @override Widget build(BuildContext c)=>PopScope(canPop:view=='list',onPopInvokedWithResult:(didPop,result){if(!didPop&&view!='list'&&!busy)back();},child:Scaffold(appBar:AppBar(title:PickText(title),leading:view=='list'?null:IconButton(onPressed:busy?null:back,icon:const Icon(Icons.arrow_back_rounded)),actions:[IconButton(tooltip:tr(c,'Refresh'),onPressed:busy?null:(){generation++;setState(()=>busy=true);load();},icon:const Icon(Icons.refresh_rounded))]),body:SafeArea(child:PageScroll(key:ValueKey(view),children:[if(busy)const LinearProgressIndicator(),if(status.isNotEmpty)...[SocialCard(child:PickText(status)),gap()],if(!ready)...[if(!busy)socialEmpty(c,Icons.lock_outline,'Account','Requires an enabled social profile in Community and a linked adult cloud account.'),...widget.extra],if(ready&&attached)...(widget.teams?teamWidgets(c):battleWidgets(c))]))));
}
