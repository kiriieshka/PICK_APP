import 'package:flutter/material.dart';
import '../data/store.dart';
import '../domain/models.dart';
import '../services/cloud.dart';
import 'design.dart';
import 'social_style.dart';
import 'feed_details.dart';

class PublicPlayerPage extends StatefulWidget {
  final AppStore store;final String id;
  const PublicPlayerPage(this.store,this.id,{super.key});
  @override State<PublicPlayerPage> createState()=>_PublicPlayerState();
}
class _PublicPlayerState extends State<PublicPlayerPage>{
  late final ProfileData player;late final PickCloud api;
  bool busy=true,more=false;String? error;Map<String,dynamic>? identity;List<Map<String,dynamic>> posts=[];List<String> badges=[];final expanded=<String>{};
  @override void initState(){super.initState();player=widget.store.data;api=PickCloud(player.profile.id);load();}
  bool get attached=>widget.store.active==player.profile.id&&widget.store.profiles.contains(player);
  Future<void> load({bool append=false,String? action})async{
    if(!mounted)return;setState(()=>busy=true);
    try{await api.load();if(!attached||!api.signedIn||api.account!=player.cloud['account'])throw CloudException(401,'Sign in to your adult account in Settings first.');
      if(action=='accept'||action=='decline'){await api.call('PUT','/v1/social/requests/${widget.id}',body:{'accept':action=='accept'});}else if(action!=null){await api.call(action,'/v1/social/follows/${widget.id}');}
      final r=obj(await api.call('GET','/v1/social/players/${widget.id}?offset=${append?posts.length:0}'));
      if(!attached)throw CloudException(401,'Session changed. Sign in again.');
      if(!mounted)return;setState((){identity=obj(r['player']);badges=(r['achievements'] as List).cast<String>();more=r['more']==true;final incoming=objects(r['posts']);posts=append?[...posts,...incoming.where((p)=>!posts.any((x)=>x['id']==p['id']))]:incoming;if(!append)expanded.clear();error=null;});
    }catch(e){if(mounted)setState((){error=e.toString();identity=null;posts=[];badges=[];expanded.clear();});}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext c){final p=identity;return PickPage('Player profile',[
    if(busy)const LinearProgressIndicator(),if(error!=null)...[subtitle(c,error!),OutlinedButton(onPressed:busy?null:()=>load(),child:const PickText('Retry'))],
    if(p!=null&&attached)...[Center(child:Column(children:[SocialAvatar(p['name'].toString(),size:78,active:true),gap(12),Text(p['name'].toString(),style:const TextStyle(fontSize:26,fontWeight:FontWeight.w900)),Text('@${p['handle']}',style:TextStyle(color:muted(c)))])),gap(14),if(p['relationship']=='incoming')Row(children:[Expanded(child:OutlinedButton(onPressed:busy?null:()=>load(action:'decline'),child:const PickText('Decline'))),const SizedBox(width:10),Expanded(child:socialButton('Accept',busy?null:()=>load(action:'accept')))])else socialButton(p['relationship']=='following'?'Remove friend':p['relationship']=='pending'?'Cancel request':'Add friend',busy?null:()async{if(p['relationship']=='following'&&!await confirm(c,'Remove friend','Remove this player from your friends?'))return;if(mounted)await load(action:p['relationship']=='none'?'PUT':'DELETE');}),Align(alignment:Alignment.centerRight,child:TextButton(onPressed:busy?null:()async{if(!await confirm(c,'Block player','Block this player?')||!mounted)return;setState(()=>busy=true);try{await api.load();if(!attached||api.account!=player.cloud['account'])throw CloudException(401,'Session changed. Sign in again.');await api.call('PUT','/v1/social/blocks/${widget.id}');if(mounted)Navigator.pop(context);}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}},child:const PickText('Block player'))),gap(12),section('Achievements'),subtitle(c,'Achievements from visible workouts only.'),gap(8),if(badges.isEmpty)const PickText('No shared achievements yet.')else Wrap(spacing:10,runSpacing:10,children:[for(final badge in badges)Chip(avatar:Icon(Icons.military_tech,color:accentText(c)),label:PickText(badge))]),gap(22),section('Activity feed'),if(posts.isEmpty)socialEmpty(c,Icons.sports_basketball_outlined,'No visible posts yet.','Only shared activity appears here.'),for(final post in posts)...[SocialCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[PickText(post['title'].toString(),style:const TextStyle(fontSize:19,fontWeight:FontWeight.w800)),gap(12),Row(children:[metric(scorePercent(post),'Accuracy'),metric('${post['made']}/${post['attempts']}','Shots made'),metric(clock(post['seconds'] as int),'Time')]),gap(8),subtitle(c,'Unverified result'),TextButton.icon(onPressed:()=>setState(()=>expanded.contains(post['id'])?expanded.remove(post['id']):expanded.add(post['id'].toString())),icon:Icon(expanded.contains(post['id'])?Icons.expand_less:Icons.expand_more),label:PickText(expanded.contains(post['id'])?'Hide details':'View workout details')),if(expanded.contains(post['id']))FeedDetails(api:api,postId:post['id'].toString(),key:ValueKey(post['id']))])),gap(10)],if(more)OutlinedButton(onPressed:busy?null:()=>load(append:true),child:const PickText('Load more posts'))
    ]]);}
}
