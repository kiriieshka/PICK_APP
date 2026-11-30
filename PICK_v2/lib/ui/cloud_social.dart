import 'package:flutter/material.dart';
import '../data/store.dart';
import '../domain/models.dart';
import '../services/cloud.dart';
import 'design.dart';
import 'social_style.dart';
import 'feed_details.dart';
import 'profile_avatar.dart';
import 'public_player.dart';

class CloudSocialPage extends StatefulWidget {
  final AppStore store;
  final bool embedded, activity;
  final List<Widget> extra;
  const CloudSocialPage(this.store, {super.key,this.embedded=false,this.activity=false,this.extra=const []});
  @override State<CloudSocialPage> createState() => CloudSocialPageState();
}
class CloudSocialPageState extends State<CloudSocialPage> {
  late final ProfileData player;
  late final PickCloud api;
  final query = TextEditingController();
  bool busy = true, ready = false, moreFeed = false; 
  String status = 'Loading…';
  Map<String,dynamic>? identity;
  List<Map<String,dynamic>> people = [], requests = [], feed = [], blocked = [], workouts = [];
  Map<String,dynamic> connections = {};
  String audience = 'followers';
  bool shareDetails=true;
  final expanded=<String>{};
  Future<void> reloadActivity() async {if(busy)return;if(!ready){setState(()=>busy=true);await init();}else{await run(()async{expanded.clear();await refresh();});}}
  String? selectedWorkout;
  bool get enabled => identity?['enabled'] == true;
  bool get attached => widget.store.active == player.profile.id && widget.store.profiles.contains(player);
  @override void initState() {super.initState();player=widget.store.data;api=PickCloud(player.profile.id);init();}
  @override void dispose(){query.dispose();super.dispose();}
  Future<void> init() async {
    try {
      await api.load();checkAccount();
      final r=await api.call('GET','/v1/social/me');identity=r==null?null:obj(r);ready=true;
      if(!mounted)return;
      if(identity!=null&&attached){final id=identity!;if(player.profile.name!=id['name']||player.profile.nickname!=id['handle']||player.cloud['identityLocked']!=true){player.profile.name=id['name'].toString();player.profile.nickname=id['handle'].toString();player.cloud['identityLocked']=true;await widget.store.persistCloud();}}
      if(enabled)await refresh();status='Ready';
    } catch(e){status=e.toString();}
    finally {if(mounted)setState(()=>busy=false);}
  }
  void checkAccount(){if(!attached || (player.profile.age??0)<18 || !api.signedIn || api.account!=player.cloud['account'])throw CloudException(401,'Sign in to the linked adult account in Settings → Account first.');}
  Future<void> refresh() async {
    if(widget.activity){
      feed=objects(await api.call('GET','/v1/social/feed?following_only=true'));moreFeed=feed.length==50;
      workouts=(await api.workouts()).where((w)=>w['deleted']!=true).toList();
      if(!workouts.any((w)=>w['id']==selectedWorkout))selectedWorkout=null;
    }else{
      requests=objects(await api.call('GET','/v1/social/requests'));
      connections=obj(await api.call('GET','/v1/social/connections'));
      for(final key in ['friends','pending']){final rows=objects(connections[key]??[]);rows.sort((a,b)=>a['name'].toString().toLowerCase().compareTo(b['name'].toString().toLowerCase()));connections[key]=rows;}
      blocked=objects(await api.call('GET','/v1/social/blocks'));
      if(mounted)await search();
    }
  }
  Future<void> search() async {people=objects(await api.call('GET','/v1/social/players?q=${Uri.encodeQueryComponent(query.text.trim())}'));}
  Future<void> run(Future<void> Function() action,{bool check=true}) async {
    if(busy)return;setState((){busy=true;status='Working…';});
    try{if(check){await api.load();checkAccount();}await action();status='Updated';}
    catch(e){status=e.toString();if(e is CloudException && (e.status==401||e.status==403)){ready=false;people=[];feed=[];requests=[];}}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Widget action(String label,Future<void> Function() fn)=>OutlinedButton(style:OutlinedButton.styleFrom(minimumSize:const Size(0,52)),onPressed:busy?null:()=>run(fn),child:PickText(label,textAlign:TextAlign.center));
  Future<void> change(String method,String path,{Map<String,dynamic>? body})async{await api.call(method,path,body:body);await refresh();}
  String person(Map<String,dynamic> p)=>'${p['name']} (@${p['handle']})';
  Future<void> openPlayer(Map<String,dynamic> p)async{await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>PublicPlayerPage(widget.store,p['id'].toString())));if(mounted&&attached)await run(refresh);}
  Widget compactPlayer(Map<String,dynamic> p)=>ListTile(contentPadding:const EdgeInsets.symmetric(horizontal:4,vertical:4),leading:CircleAvatar(radius:24,backgroundColor:lineColor(context),child:Text(p['name'].toString().trim().isEmpty?'P':String.fromCharCode(p['name'].toString().trim().runes.first).toUpperCase(),style:TextStyle(color:accentText(context),fontWeight:FontWeight.w800))),title:Text(p['name'].toString(),style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text('@${p['handle']}'),trailing:const Icon(Icons.chevron_right_rounded),onTap:busy?null:()=>openPlayer(p));
  Widget playerTile(Map<String,dynamic> p,{required bool incoming})=>incoming?SocialCard(child:Column(children:[compactPlayer(p),Row(children:[Expanded(child:action('Decline',()=>change('PUT','/v1/social/requests/${p['id']}',body:{'accept':false}))),const SizedBox(width:8),Expanded(child:socialButton('Accept',busy?null:()=>run(()=>change('PUT','/v1/social/requests/${p['id']}',body:{'accept':true}))))])])):compactPlayer(p);
  String get rootView=>widget.activity?'feed':'connections';
  late String view=rootView;
  void show(String value){setState(()=>view=value);}
  void backView(){show(rootView);}

  Widget feedCard(BuildContext c,Map<String,dynamic> p){
    final author=obj(p['author']);final name=author['name']?.toString()??'';final id=p['id'].toString();final opened=expanded.contains(id);final bytes=p['mine']==true?avatarBytes(player.profile.avatar):null;
    final timestamp=p['created'];final date=timestamp is num?DateTime.fromMillisecondsSinceEpoch(timestamp.toInt()*1000).toLocal():null;
    return Padding(padding:const EdgeInsets.only(bottom:12),child:SocialCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[if(bytes!=null)CircleAvatar(radius:23,backgroundImage:MemoryImage(bytes))else SocialAvatar(name,active:true),const SizedBox(width:12),Expanded(child:InkWell(onTap:p['mine']==true?null:()=>openPlayer(author),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(name,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800)),Text('@${author['handle']??''}',style:TextStyle(color:muted(c),fontSize:12)),if(date!=null)Text(MaterialLocalizations.of(c).formatShortDate(date),style:TextStyle(color:muted(c),fontSize:11))]))),if(p['mine']==true)PopupMenuButton<String>(enabled:!busy,onSelected:(_)async{if(await confirm(c,'Remove post','Remove this publication?')&&mounted)await run(()=>change('DELETE','/v1/social/posts/${p['id']}'));},itemBuilder:(_)=>[const PopupMenuItem(value:'delete',child:PickText('Remove post'))])]),gap(16),
      PickText(p['title'].toString(),style:const TextStyle(fontSize:21,fontWeight:FontWeight.w800)),gap(12),
      Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(scorePercent(p),style:TextStyle(color:accentText(c),fontSize:39,fontWeight:FontWeight.w900)),subtitle(c,'Accuracy')])),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text("${p['made']} / ${p['attempts']}",style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800)),subtitle(c,'Shots made')])),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.end,children:[Text(clock(p['seconds'] as int),style:const TextStyle(fontSize:17,fontWeight:FontWeight.w700)),subtitle(c,'Time')]))]),gap(8),
      if((p['attempts'] as num)>0)ClipRRect(borderRadius:BorderRadius.circular(5),child:LinearProgressIndicator(value:((p['made'] as num)/(p['attempts'] as num)).clamp(0,1).toDouble(),minHeight:5,color:orange,backgroundColor:lineColor(c))),gap(12),const Divider(height:1),
      if(opened)...[gap(14),FeedDetails(key:ValueKey(id),api:api,postId:id),gap(8),const Divider(height:1)],
      Row(children:[Expanded(child:subtitle(c,'Unverified result')),TextButton.icon(onPressed:()=>setState(()=>opened?expanded.remove(id):expanded.add(id)),icon:Icon(opened?Icons.expand_less:Icons.expand_more),label:PickText(opened?'Hide details':'View workout details'))])])));
  }
  List<Widget> feedView(BuildContext c)=>[
    if(widget.activity)...[
    if(enabled)Padding(padding:const EdgeInsets.only(bottom:12),child:SocialCard(onTap:busy?null:()=>show('publish'),child:Row(children:[const OrangeIcon(Icons.add_rounded),const SizedBox(width:12),const Expanded(child:PickText('Share a workout',style:TextStyle(fontWeight:FontWeight.w800))),Icon(Icons.chevron_right,color:muted(c))]))),
    if(feed.isEmpty)socialEmpty(c,Icons.sports_basketball_outlined,'No visible posts yet.','Publish your first workout or add friends.'),
    for(final p in feed)feedCard(c,p),if(moreFeed)action('Load more posts',()async{final rows=objects(await api.call('GET','/v1/social/feed?following_only=true&offset=${feed.length}'));moreFeed=rows.length==50;feed.addAll(rows.where((r)=>!feed.any((old)=>old['id']==r['id'])));}),gap(),
    ]else ...friendsView(c),
  ];
  List<Widget> friendsView(BuildContext c)=>[
    socialRow(c,Icons.person_search_rounded,'Find players',onTap:busy?null:()=>show('search')),
    SocialCard(child:Row(children:[Expanded(child:InkWell(onTap:busy?null:()=>show('requests'),child:Column(children:[Icon(Icons.person_add_alt_1,color:accentText(c)),gap(8),PickText('Friend requests',textAlign:TextAlign.center),Text('${requests.length}',style:TextStyle(color:accentText(c),fontWeight:FontWeight.bold))]))),const SizedBox(width:10),Expanded(child:InkWell(onTap:busy?null:()=>show('pending'),child:Column(children:[Icon(Icons.schedule_rounded,color:accentText(c)),gap(8),const PickText('Sent requests',textAlign:TextAlign.center),Text('${objects(connections['pending']??[]).length}',style:TextStyle(color:accentText(c),fontWeight:FontWeight.bold))]))) ])),
    gap(22),Row(children:[Expanded(child:section('My friends')),Text('${objects(connections['friends']??[]).length}',style:TextStyle(color:accentText(c),fontWeight:FontWeight.bold))]),gap(8),
    if(objects(connections['friends']??[]).isEmpty)socialEmpty(c,Icons.people_outline,'No friends yet.','Find players and send a friend request.') else SocialCard(child:Column(children:[for(final (i,p) in objects(connections['friends']??[]).indexed)...[if(i>0)const Divider(height:1),compactPlayer(p)]])),
    gap(20),socialRow(c,Icons.block_rounded,'Blocked players',onTap:busy?null:()=>show('blocked')),
  ];
  List<Widget> viewContent(BuildContext c)=>switch(view){
    'search'=>[TextField(controller:query,enabled:!busy,decoration:InputDecoration(labelText:tr(c,'Name or handle'),prefixIcon:Icon(Icons.search))),action('Search',search),
        if(people.isNotEmpty)SocialCard(child:Column(children:[for(final (i,p) in people.indexed)...[if(i>0)const Divider(height:1),compactPlayer(p)]]))else if(query.text.trim().isNotEmpty&&!busy)socialEmpty(c,Icons.person_search_rounded,'No players found.','Try another name or handle.')],
    'connections'=>friendsView(c),
    'requests'=>[if(requests.isEmpty)socialEmpty(c,Icons.person_add_alt_1,'No pending requests.','New friend requests will appear here.'),for(final p in requests)...[playerTile(p,incoming:true),gap(8)]],
    'pending'=>[if(objects(connections['pending']??[]).isEmpty)socialEmpty(c,Icons.schedule_rounded,'No pending requests.','Sent friend requests will appear here.'),for(final p in objects(connections['pending']??[]))compactPlayer(p)],
    'publish'=>[SocialCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[subtitle(c,'Choose a synced workout and who can see it.'),gap(12),
        if(workouts.isEmpty)const PickText('No synced workouts yet.') else DropdownButtonFormField<String>(value:selectedWorkout,isExpanded:true,items:[for(final w in workouts)DropdownMenuItem(value:w['id'].toString(),child:PickText('${obj(obj(w['workout'])['drill'])['title']} • ${obj(w['workout'])['started'].toString().split('T').first}',overflow:TextOverflow.ellipsis))],onChanged:busy?null:(v)=>setState(()=>selectedWorkout=v),decoration:InputDecoration(labelText:tr(c,'Workout'))),
        DropdownButtonFormField<String>(value:audience,items:const [DropdownMenuItem(value:'followers',child:PickText('Friends only')),DropdownMenuItem(value:'public',child:PickText('All signed-in social players'))],onChanged:busy?null:(v)=>setState(()=>audience=v??'followers')),
        SwitchListTile(contentPadding:EdgeInsets.zero,title:const PickText('Share shot chart and detailed stats'),subtitle:const PickText('Shares recorded court positions, not GPS.'),value:shareDetails,onChanged:busy?null:(v)=>setState(()=>shareDetails=v)),gap(8),
        FilledButton(onPressed:busy||selectedWorkout==null?null:()async{if(await confirm(c,'Publish summary?',shareDetails?'Share summary, shot positions and detailed stats with the selected audience?':'Share only the workout summary with the selected audience?')){if(mounted)await run(()async{await change('POST','/v1/social/posts',body:{'workout_id':selectedWorkout,'audience':audience,'share_details':shareDetails});expanded.clear();view='feed';});}},child:const PickText('Publish workout'))]))],
    'blocked'=>[if(blocked.isEmpty)socialEmpty(c,Icons.block_rounded,'No blocked players.','Blocked players will appear here.'),for(final p in blocked)tile(c,Icons.block,person(p),'Blocked',trailing:TextButton(onPressed:busy?null:()=>run(()=>change('DELETE','/v1/social/blocks/${p['id']}')),child:const PickText('Unblock')))],
    _=>feedView(c),
  };
  String get viewTitle=>switch(view){'search'=>'Find players','connections'=>'Friends','requests'=>'Friend requests','pending'=>'Sent requests','publish'=>'Publish workout','blocked'=>'Blocked players',_=>'Activity feed'};
  @override Widget build(BuildContext c){
    final content=<Widget>[
      if(widget.activity)...[if(view!='feed')Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:busy?null:()=>show('feed'),icon:const Icon(Icons.arrow_back_rounded),label:const PickText('Back to feed')))]else ...[Row(children:[Expanded(child:heading(viewTitle))]),gap(14)],
      if(busy)const LinearProgressIndicator(),
      if(!busy&&status!='Ready'&&status!='Updated')SocialCard(child:PickText(status)),
      if(!ready)...[if(view==rootView)...widget.extra,socialButton('Retry',busy?null:(){setState(()=>busy=true);init();})],
      if(ready&&attached)...[if(!enabled&&view==rootView)...[...widget.extra,socialEmpty(c,Icons.groups_outlined,'Account','Open Settings → Account to finish linking your player identity.')]else ...viewContent(c)],
    ];
    return PopScope(canPop:view==rootView,onPopInvokedWithResult:(didPop,result){if(!didPop&&view!=rootView&&!busy)backView();},child:widget.activity?Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:content):Scaffold(appBar:AppBar(leading:view!=rootView?IconButton(onPressed:busy?null:backView,icon:const Icon(Icons.arrow_back_rounded)):null,title:view==rootView?null:const SizedBox.shrink()),body:SafeArea(child:RefreshIndicator(onRefresh:reloadActivity,child:PageScroll(key:ValueKey(view),children:content)))));
  }
}
