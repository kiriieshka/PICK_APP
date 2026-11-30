import 'package:flutter/material.dart';
import '../data/store.dart';
import '../domain/models.dart';
import '../services/cloud.dart';
import 'design.dart';
import 'social_style.dart';

Future<PickCloud> eventCloud(AppStore store,ProfileData p) async {
  final api=PickCloud(p.profile.id);await api.load();
  if(store.active!=p.profile.id||!api.signedIn||api.account!=p.cloud['account'])throw CloudException(401,'Sign in to your adult account in Settings first.');
  return api;
}
class PassPage extends StatefulWidget {
  final AppStore store;final String? teamId;final String? teamName;
  const PassPage(this.store,{super.key,this.teamId,this.teamName});
  @override State<PassPage> createState()=>_PassPageState();
}
class _PassPageState extends State<PassPage>{
  late final ProfileData player;Map<String,dynamic>? data;bool busy=true;String? error;
  String get endpoint=>widget.teamId==null?'/v1/passes/personal':'/v1/teams/${widget.teamId}/pass';
  bool get team=>widget.teamId!=null;
  @override void initState(){super.initState();player=widget.store.data;load();}
  Future<void> load({bool activate=false})async{
    if(mounted)setState((){busy=true;error=null;});
    try{final api=await eventCloud(widget.store,player);final result=obj(await api.call(activate?'POST':'GET',activate?'$endpoint/test':endpoint));if(mounted)setState(()=>data=result);}
    catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext c){final d=data;final active=d?['active']==true;final canManage=!team||d?['can_manage']==true;return PickPage(team?'Team subscription':'Personal subscription',[
    if(widget.teamName!=null)heading(widget.teamName!),gap(),
    Container(padding:const EdgeInsets.all(24),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFFAD3500),Color(0xFFF2660B)]),borderRadius:BorderRadius.circular(22)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(team?Icons.groups_rounded:Icons.workspace_premium_rounded,color:Colors.white,size:40),gap(),PickText(team?'TEAM PASS':'PICK PASS',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:30,color:Colors.white)),PickText(team?'Access to 5×5':'Access to 1×1 and 3×3',style:const TextStyle(color:Colors.white,fontSize:17))])),gap(16),
    if(busy)const LinearProgressIndicator(),if(error!=null)...[PickText(error!),OutlinedButton(onPressed:busy?null:()=>load(),child:const PickText('Retry'))],
    if(d!=null)...[SocialCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[PickText(active?'Test subscription active':'No active subscription',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:19)),if(active&&d['expires'] is num)Text('${DateTime.fromMillisecondsSinceEpoch((d['expires'] as num).toInt()*1000).toLocal()}'.split(' ').first),gap(),const PickText('Development access only. No money is charged.') ])),gap(),if(canManage&&d['test_available']==true)socialButton(active?'Extend test access':'Activate test subscription',busy?null:()=>load(activate:true),icon:Icons.workspace_premium),if(!canManage)const PickText('Only the team owner can manage this subscription.'),if(d['test_available']!=true)const PickText('Store purchases are not connected in this build.')]
  ]);}
}
class PridurocPage extends StatefulWidget{
  final AppStore store;const PridurocPage(this.store,{super.key});
  @override State<PridurocPage> createState()=>_PridurocPageState();
}
class _PridurocPageState extends State<PridurocPage>{
  late final ProfileData player;Map<String,dynamic>? state;bool busy=true;String? error;String? selectedTeam;
  @override void initState(){super.initState();player=widget.store.data;load();}
  Future<void> load({String? method,String? path,Map<String,dynamic>? body})async{
    if(mounted)setState((){busy=true;error=null;});
    try{final api=await eventCloud(widget.store,player);if(method!=null)await api.call(method,path!,body:body);final result=obj(await api.call('GET','/v1/priduroc'));if(!mounted)return;setState((){state=result;final teams=objects(result['teams']);if(!teams.any((t)=>t['id']==selectedTeam))selectedTeam=teams.isEmpty?null:teams.first['id'].toString();});}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  Widget category(BuildContext c,String key,String title,String desc,Map<String,dynamic> pass,{String? tid}){
    final rows=objects(state?['entries']).where((e)=>e['category']==key&&e['team_id']==tid).toList();final e=rows.isEmpty?null:rows.first;final active=pass['active']==true;
    return Padding(padding:const EdgeInsets.only(bottom:12),child:SocialCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Container(width:88,height:76,decoration:BoxDecoration(color:orange.withOpacity(.16),borderRadius:BorderRadius.circular(15)),child:Center(child:Text(title,style:TextStyle(color:accentText(c),fontSize:29,fontWeight:FontWeight.w900)))),const SizedBox(width:16),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[PickText(desc,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)),gap(5),PickText(active?'Subscription active':key=='5v5'?'Team subscription required':'Personal subscription required',style:TextStyle(color:muted(c)))])),Icon(active?Icons.check_circle_outline:Icons.lock_outline,color:accentText(c))]),gap(14),
      if(e!=null)...[PickText(e['eligible']==true?'Registration saved':'Registration needs an active subscription',style:TextStyle(color:accentText(c),fontWeight:FontWeight.w700)),gap(),OutlinedButton(onPressed:busy?null:()=>load(method:'DELETE',path:'/v1/priduroc/registrations/${e['id']}'),child:const PickText('Cancel registration'))]
      else if(active&&(key!='5v5'||tid!=null))socialButton('Register',busy?null:()=>load(method:'POST',path:'/v1/priduroc/registrations',body:{'category':key,if(tid!=null)'team_id':tid}),icon:Icons.how_to_reg_outlined)
      else if(key!='5v5')OutlinedButton(onPressed:busy?null:()async{await Navigator.of(c).push(MaterialPageRoute<void>(builder:(_)=>PassPage(widget.store)));if(mounted)load();},child:const PickText('Personal subscription'))
      else const PickText('The team owner activates the team pass in Teams.',style:TextStyle(fontSize:13))
    ])));
  }
  @override Widget build(BuildContext c){final s=state;final teams=objects(s?['teams']);final selected=teams.where((t)=>t['id']==selectedTeam).toList();final t=selected.isEmpty?null:selected.first;return PickPage('Priduroc Battle',[
    Container(padding:const EdgeInsets.all(24),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF161616),Color(0xFFB63B00)]),borderRadius:BorderRadius.circular(22)),child:Stack(children:[Positioned(right:-10,bottom:-8,child:Icon(Icons.sports_basketball,color:Colors.orange.withOpacity(.25),size:110)),Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const PickText('PICK / TOURNAMENT',style:TextStyle(color:Color(0xFFFFB77E),fontWeight:FontWeight.w800)),gap(),const PickText('Priduroc Battle',style:TextStyle(color:Colors.white,fontSize:32,fontWeight:FontWeight.w900)),gap(),const PickText('Choose your game format.',style:TextStyle(color:Colors.white))])])),gap(18),
    if(busy)const LinearProgressIndicator(),if(error!=null)...[PickText(error!),OutlinedButton(onPressed:busy?null:()=>load(),child:const PickText('Retry'))],
    if(s!=null)...[category(c,'1v1','1×1','One on one',obj(s['personal'])),category(c,'3v3','3×3','Three on three',obj(s['personal'])),if(teams.isNotEmpty)...[DropdownButtonFormField<String>(isExpanded:true,value:selectedTeam,decoration:InputDecoration(labelText:tr(c,'Choose your team')),items:[for(final v in teams)DropdownMenuItem(value:v['id'].toString(),child:Text(v['name'].toString(),overflow:TextOverflow.ellipsis))],onChanged:busy?null:(v)=>setState(()=>selectedTeam=v)),gap()],category(c,'5v5','5×5','Team basketball',t==null?{}:obj(t['pass']),tid:t?['id']?.toString()),const PickText('Registration is a category entry, not a scheduled match.')]
  ]);}
}
