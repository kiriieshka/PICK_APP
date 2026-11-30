import 'dart:async';
import 'package:flutter/material.dart';
import '../data/store.dart';
import '../domain/models.dart';
import '../services/cloud.dart';
import 'design.dart';
import 'social_style.dart';

class TeamChatsPage extends StatefulWidget {
  final AppStore store;
  const TeamChatsPage(this.store,{super.key});
  @override State<TeamChatsPage> createState()=>_TeamChatsState();
}
class _TeamChatsState extends State<TeamChatsPage>{
  late final ProfileData player=widget.store.data;
  late final PickCloud api=PickCloud(player.profile.id);
  bool busy=true;String? error;List<Map<String,dynamic>> teams=[];
  @override void initState(){super.initState();load();}
  Future<void> load()async{
    if(mounted)setState(()=>busy=true);
    try{await api.load();if(widget.store.active!=player.profile.id||!api.signedIn||api.account!=player.cloud['account'])throw CloudException(401,'Sign in first.');
      final rows=objects(await api.call('GET','/v1/teams'));if(mounted)setState((){teams=rows;error=null;});
    }catch(e){if(mounted)setState((){teams=[];error=e.toString();});}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext c)=>PickPage('Team chats',[
    if(busy)const LinearProgressIndicator(),if(error!=null)SocialCard(child:PickText(error!)),
    if(!busy&&error==null&&teams.isEmpty)socialEmpty(c,Icons.forum_outlined,'No teams yet.','Create your team or accept an invitation.'),
    for(final t in teams)socialRow(c,Icons.forum_outlined,t['name'].toString(),sub:roleLabel(t['role']),onTap:()=>open(c,TeamChatPage(widget.store,t['id'].toString(),t['name'].toString()))),
  ],actions:[IconButton(onPressed:busy?null:load,icon:const Icon(Icons.refresh),tooltip:tr(c,'Refresh'))]);
}

class TeamChatPage extends StatefulWidget{
  final AppStore store;final String teamId,name;
  const TeamChatPage(this.store,this.teamId,this.name,{super.key});
  @override State<TeamChatPage> createState()=>_TeamChatState();
}
class _TeamChatState extends State<TeamChatPage> with WidgetsBindingObserver {
  late final ProfileData player=widget.store.data;
  late final PickCloud api=PickCloud(player.profile.id);
  final input=TextEditingController();final scroll=ScrollController();
  final List<Map<String,dynamic>> older=[];
  List<Map<String,dynamic>> latest=[];
  Timer? timer;bool loading=false,sending=false,ready=false,foreground=true,initial=true;
  int? before;String? error,pendingId,pendingText;
  String get path=>'/v1/teams/${widget.teamId}/messages';
  bool get attached=>widget.store.active==player.profile.id&&widget.store.profiles.contains(player);
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);widget.store.addListener(profileChanged);refresh();timer=Timer.periodic(const Duration(seconds:3),(_){if(foreground&&mounted&&ModalRoute.of(context)?.isCurrent==true)refresh();});}
  void profileChanged(){if(!attached&&mounted){setState((){latest=[];older.clear();ready=false;error='Chat unavailable.';});}}
  @override void didChangeAppLifecycleState(AppLifecycleState state){foreground=state==AppLifecycleState.resumed;if(foreground)refresh();}
  @override void dispose(){timer?.cancel();widget.store.removeListener(profileChanged);WidgetsBinding.instance.removeObserver(this);input.dispose();scroll.dispose();super.dispose();}
  Future<void> check()async{await api.load();if(!attached||!api.signedIn||api.account!=player.cloud['account'])throw CloudException(401,'Sign in first.');}
  void fail(Object e){if(!mounted)return;setState((){error=e.toString();if(e is CloudException&&(e.status==401||e.status==403||e.status==404)){latest=[];older.clear();before=null;ready=false;}});}
  Future<void> refresh({bool earlier=false})async{
    if(loading||sending||!mounted||!attached)return;
    final cursor=before;if(earlier&&cursor==null)return;
    setState(()=>loading=true);
    try{
      await check();final r=obj(await api.call('GET',earlier?'$path?before=$cursor':path));final rows=objects(r['messages']);
      var next=r['before'] as int?;
      final retained=<Map<String,dynamic>>[];
      if(!earlier&&older.isNotEmpty){
        final pages=(older.length/50).ceil();
        for(var i=0;i<pages&&next!=null;i++){final page=obj(await api.call('GET','$path?before=$next'));retained.insertAll(0,objects(page['messages']));next=page['before'] as int?;}
      }
      if(!mounted||!attached)return;
      setState((){
        if(earlier){older.insertAll(0,rows);before=next;}
        else{ // Refresh entire visible window to respect blocking/revoked access; older history is reloaded on demand.
          latest=rows;older..clear()..addAll(retained);before=next;
        }
        ready=true;error=null;initial=false;
      });
    }catch(e){fail(e);}finally{if(mounted)setState(()=>loading=false);}
  }
  Future<void> send()async{
    if(sending||loading||!ready||!attached)return;
    final text=input.text.trim();if(text.isEmpty||text.length>1000)return;
    if(pendingText!=text){pendingText=text;pendingId=newId();}
    setState(()=>sending=true);
    try{await check();await api.call('POST',path,body:{'client_id':pendingId,'text':text});if(!mounted||!attached)return;
      if(input.text.trim()==text)input.clear();pendingId=null;pendingText=null;error=null;
    }catch(e){fail(e);return;}finally{if(mounted)setState(()=>sending=false);}
    await refresh();if(mounted&&scroll.hasClients)scroll.animateTo(0,duration:const Duration(milliseconds:200),curve:Curves.easeOut);
  }
  String time(dynamic value){if(value is! int)return '';final d=DateTime.fromMillisecondsSinceEpoch(value).toLocal();return '${d.day.toString().padLeft(2,'0')}.${d.month.toString().padLeft(2,'0')}  ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';}
  Widget bubble(BuildContext c,Map<String,dynamic> row){final mine=row['mine']==true;final who=row['author'];final name=who is Map?who['name']?.toString()??'':tr(c,'Former player');return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:ConstrainedBox(constraints:BoxConstraints(maxWidth:MediaQuery.sizeOf(c).width*.78),child:Container(margin:const EdgeInsets.symmetric(vertical:5),padding:const EdgeInsets.symmetric(horizontal:14,vertical:10),decoration:BoxDecoration(color:mine?const Color(0xFFB63D00):panelColor(c),borderRadius:BorderRadius.circular(17)),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[if(!mine)...[Text(name,style:TextStyle(color:accentText(c),fontWeight:FontWeight.w800,fontSize:12)),gap(4)],Text(row['text'].toString(),style:TextStyle(color:mine?Colors.white:Theme.of(c).colorScheme.onSurface,fontSize:16)),gap(5),Text(time(row['created']),style:TextStyle(color:mine?Colors.white70:muted(c),fontSize:11))]))));}
  @override Widget build(BuildContext c){final rows=[...older,...latest];return Scaffold(appBar:AppBar(title:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(widget.name,maxLines:1,overflow:TextOverflow.ellipsis),const PickText('Team chat',style:TextStyle(fontSize:12))]),actions:[IconButton(onPressed:loading||sending?null:()=>refresh(),tooltip:tr(c,'Refresh chat'),icon:const Icon(Icons.refresh))]),body:SafeArea(child:Column(children:[if(initial&&loading)const LinearProgressIndicator(),if(error!=null)Padding(padding:const EdgeInsets.all(8),child:SocialCard(child:PickText(error!))),Expanded(child:!ready?Center(child:PickText(initial&&loading?'Loading…':'Chat unavailable.')):rows.isEmpty?Center(child:Padding(padding:const EdgeInsets.all(24),child:socialEmpty(c,Icons.forum_outlined,'No messages yet.','Start the conversation with your team.'))):ListView.builder(controller:scroll,reverse:true,padding:const EdgeInsets.fromLTRB(16,8,16,12),itemCount:rows.length+(before!=null?1:0),itemBuilder:(c,i)=>i==rows.length?TextButton(onPressed:loading||sending?null:()=>refresh(earlier:true),child:const PickText('Load earlier messages')):bubble(c,rows[rows.length-1-i]))),if(ready)Padding(padding:const EdgeInsets.fromLTRB(12,6,12,10),child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[Expanded(child:TextField(controller:input,onChanged:(_)=>setState((){}),minLines:1,maxLines:4,maxLength:1000,decoration:InputDecoration(hintText:tr(c,'Message'),counterText:'',filled:true,fillColor:panelColor(c)))),const SizedBox(width:8),FilledButton(onPressed:sending||loading||input.text.trim().isEmpty?null:send,style:FilledButton.styleFrom(minimumSize:const Size(52,52),padding:EdgeInsets.zero,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18))),child:sending?const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Icon(Icons.send_rounded))]))])));}
}
