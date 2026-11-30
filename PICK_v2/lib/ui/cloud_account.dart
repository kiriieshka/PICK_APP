import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../data/store.dart';
import '../domain/models.dart';
import '../services/cloud.dart';
import 'design.dart';

/// Stage 2A: explicit opt-in cloud account; never replaces the offline player.
class CloudAccountPage extends StatefulWidget {
  final AppStore store;
  const CloudAccountPage(this.store,{super.key});
  @override State<CloudAccountPage> createState()=>_CloudAccountPageState();
}
class _CloudAccountPageState extends State<CloudAccountPage> {
  late final ProfileData player;
  late final PickCloud api;
  final email=TextEditingController(),password=TextEditingController(),token=TextEditingController();
  bool busy=true,adult=false;
  String status='Loading secure session…';
  Map<String,dynamic>? stats;
  AppStore get store=>widget.store;
  bool get eligible=>(player.profile.age??0)>=18;
  @override void initState(){super.initState();player=store.data;api=PickCloud(player.profile.id);_init();}
  Future<void> _init()async{try{await api.load();if(api.signedIn && api.account!=player.cloud['account'])await api.forget();if(api.signedIn&&eligible)await reconcileIdentity();status='Ready';}catch(_){status='Could not load cloud account. Check your connection.';}finally{if(mounted)setState(()=>busy=false);}}
  @override void dispose(){email.dispose();password.dispose();token.dispose();super.dispose();}
  bool get attached=>store.profiles.contains(player);
  Future<void> run(Future<String> Function() action) async {
    if(busy)return;setState((){busy=true;status='Working…';});
    try {if(!attached)throw CloudException(409,'Local profile no longer exists.');final result=await action();if(mounted)setState(()=>status=result);}
    catch(e){if(mounted)setState(()=>status=e is CloudException?e.message:'Operation failed. Local results are retained; retry after checking the server.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Map<String,dynamic> get revisions=>obj(player.cloud['revisions']??{});
  Future<void> persist()async{await store.persistCloud();}
  void requireAccount(){if(!eligible)throw CloudException(403,'Cloud is restricted to adult profiles in this development version.');if(!api.signedIn||api.account!=player.cloud['account'])throw CloudException(401,'Sign in to the linked account first.');}
  Future<String> login()async{
    if(!eligible||!adult)throw CloudException(403,'Confirm age and use an adult local player.');
    await api.login(email.text.trim(),password.text,expectedAccount:player.cloud['account'] as String?);
    player.cloud['account']=api.account;await persist();password.clear();await reconcileIdentity();return 'Cloud account linked to this local player. No workouts uploaded yet.';
  }
  Future<String> sync()async{
    requireAccount();
    final initial=List<WorkoutResult>.of(player.workouts);
    final operations=player.outbox.map((o)=>Map<String,dynamic>.of(o)).toList();
    final rev=revisions;int uploaded=0,deleted=0,imported=0;final failures=<String>[];
    // Upload all current workouts, including pre-stage-2 records. Known revisions
    // protect against overwriting newer remote edits. Exact retries are idempotent.
    for(final w in initial){
      try {
        final r=obj(await api.call('PUT','/v1/workouts/${w.id}',body:{'revision':rev[w.id]??0,'workout':cloudWorkout(w)}));
        rev[w.id]=r['revision'];uploaded++;
        player.outbox.removeWhere((o)=>operations.any((old)=>old['operationId']==o['operationId']&&old['id']==w.id&&old['entity']=='workout'&&old['action']=='upsert'));
        player.cloud['revisions']=rev;await persist();
      } on CloudException catch(e){if(e.status==0||e.status==401||e.status>=500)rethrow;failures.add('${w.drill.title}: ${e.message}');}
    }
    final deleteIds=operations.where((o)=>o['entity']=='workout'&&o['action']=='delete').map((o)=>o['id'] as String).toSet();
    for(final id in deleteIds){
      if(player.workouts.any((w)=>w.id==id))continue;
      try {
        if(rev[id]!=null){final r=obj(await api.call('DELETE','/v1/workouts/$id?revision=${rev[id]}'));rev[id]=r['revision'];deleted++;}
        else { // No confirmed upload: never delete an unrecognized server record.
          final remote=await api.workouts();if(remote.any((r)=>r['id']==id && r['deleted']!=true))throw CloudException(409,'Unrecognized remote workout; deletion requires review.');
        }
        player.outbox.removeWhere((o)=>operations.any((old)=>old['operationId']==o['operationId']&&old['id']==id&&old['entity']=='workout'));
        player.cloud['revisions']=rev;await persist();
      } on CloudException catch(e){if(e.status==0||e.status==401||e.status>=500)rethrow;failures.add('Deletion: ${e.message}');}
    }
    // Restore missing server records only. Never overwrite or erase local records
    // on conflict; a pending local deletion always wins over automatic import.
    final remote=await api.workouts();
    for(final row in remote){
      final id=row['id'] as String;
      if(row['deleted']==true||player.workouts.any((w)=>w.id==id)||player.outbox.any((o)=>o['id']==id&&o['action']=='delete'))continue;
      player.workouts.add(WorkoutResult.fromJson(obj(row['workout'])));rev[id]=row['revision'];imported++;
    }
    player.workouts.sort((a,b)=>b.started.compareTo(a.started));player.cloud['revisions']=rev;await persist();
    stats=obj(await api.call('GET','/v1/analytics'));
    return '$uploaded workouts acknowledged • $imported restored • $deleted deleted. ${failures.isEmpty?'No conflicts.':failures.join('\n')}' ;
  }
  Future<void> reconcileIdentity()async{
    final row=obj(await api.call('GET','/v1/profiles/me'));
    player.cloud['profileRevision']??=row['revision'];
    final remote=row['profile'];
    if(remote is Map && remote['age'] is int && remote['age']>=18){
      final r=await api.call('GET','/v1/social/me');
      if(r!=null){final id=obj(r);player.profile.name=id['name'].toString();player.profile.nickname=id['handle'].toString();player.cloud['identityLocked']=true;}
    }
    await persist();
  }
  Future<String> linkIdentity()async{
    requireAccount();
    final current=await api.call('GET','/v1/social/me');
    if(current!=null){await reconcileIdentity();return 'Player identity already linked.';}
    final p=player.profile;final nickname=p.nickname.trim().toLowerCase();
    if(!RegExp(r'^[a-z0-9_]{3,30}$').hasMatch(nickname)||p.name.trim().isEmpty||p.name.trim().length>80)throw CloudException(422,'Choose a name and a unique nickname (3–30 lowercase Latin letters, digits or underscore)');
    await api.call('PUT','/v1/social/me',body:{'handle':nickname,'name':p.name.trim(),'enabled':true});
    await reconcileIdentity();return 'Player identity linked.';
  }
  Future<String> uploadProfile()async{
    requireAccount();final revision=player.cloud['profileRevision']??1;
    final r=obj(await api.call('PUT','/v1/profiles/me',body:{'revision':revision,'profile':cloudProfile(player.profile)}));
    player.cloud['profileRevision']=r['revision'];await persist();await reconcileIdentity();return 'Profile saved privately on server.';
  }
  Future<String> restoreProfile()async{
    requireAccount();final row=obj(await api.call('GET','/v1/profiles/me'));final data=obj(row['profile']);
    if(data.isEmpty)return 'No server profile saved yet.';
    final p=PlayerProfile.fromJson(data..['id']=player.profile.id);final local=player.profile;
    if(player.cloud['identityLocked']!=true){local.name=p.name;local.nickname=p.nickname;}local.position=p.position;local.level=p.level;local.goals=p.goals;local.age=p.age;local.height=p.height;local.privacy='Private';
    player.cloud['profileRevision']=row['revision'];await persist();return 'Server profile restored. Workouts unchanged.';
  }
  Widget action(String label,Future<String> Function() fn)=>OutlinedButton(onPressed:busy?null:()=>run(fn),child:PickText(label));
  @override Widget build(BuildContext c)=>PopScope(canPop:!busy,child:Scaffold(appBar:AppBar(title:const PickText('PICK Cloud')),body:SafeArea(child:PageScroll(children:[
    heading('Account & sync'),subtitle(c,'Stage 2A • ${api.base}'),gap(),Panel(child:PickText(status)),if(busy)const LinearProgressIndicator(),gap(),
    PickText('Local player: ${player.profile.name}'),const PickText('Cloud is optional, private and for adult test profiles only. Use test email and password. No AI or competitive verification.'),
    if(!eligible)const Panel(child:PickText('Set the local profile age to 18+ only if you are an adult. Child cloud profiles are not supported yet.')),
    if(!api.signedIn&&eligible)...[
      TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:InputDecoration(labelText:tr(c,'Email'))),
      TextField(controller:password,obscureText:true,decoration:InputDecoration(labelText:tr(c,'Password (12+ characters)'))),
      CheckboxListTile(value:adult,onChanged:busy?null:(v)=>setState(()=>adult=v??false),title:const PickText('I am 18+ and want to link this local player')),
      const PickText('Your player name and unique nickname are fixed at registration. They are visible to signed-in adult players; workouts are private until you publish.'),
      action('Register',()async{if(!adult)throw CloudException(403,'Confirm adult status first.');await api.public('POST','/v1/auth/register',body:{'email':email.text.trim(),'password':password.text,'adult':true,'profile':cloudProfile(player.profile)});return 'Check the development mailbox for the verification token.';}),
      action('Sign in',login),
      TextField(controller:token,decoration:InputDecoration(labelText:tr(c,'Verification / reset token'))),
      action('Verify email',()async{await api.public('POST','/v1/auth/verify-email',body:{'token':token.text.trim()});token.clear();return 'Email verified. Sign in now.';}),
      action('Request reset / resend verification',()async{await api.public('POST','/v1/auth/password/reset/request',body:{'email':email.text.trim()});return 'Check the development mailbox.';}),
      action('Reset password',()async{await api.public('POST','/v1/auth/password/reset/confirm',body:{'token':token.text.trim(),'password':password.text});token.clear();password.clear();return 'Password changed. Sign in.';}),
    ],
    if(api.signedIn)...[
      if(eligible)...[
        FilledButton(onPressed:busy?null:()=>run(sync),child:const PickText('Sync workouts now')),
        action('Upload player profile',uploadProfile),
        if(player.cloud['identityLocked']!=true)action('Link existing player identity',linkIdentity),
        if(player.cloud['identityLocked']==true)action('Social access',()async{final r=obj(await api.call('GET','/v1/social/me'));if(!mounted)return 'Ready';final enabled=r['enabled']==true;if(!await confirm(context,enabled?'Disable social profile?':'Enable social profile?',enabled?'Your posts and follow relationships will be removed. Private workouts will remain.':'Signed-in adult players can find your display name and handle. Workout summaries are shared only when you publish.'))return 'Ready';await api.call('PUT','/v1/social/me',body:{'handle':r['handle'],'name':r['name'],'enabled':!enabled});return 'Updated';}),
        OutlinedButton(onPressed:busy?null:()async{if(await confirm(c,'Restore server profile?','This replaces the local name, age, height and player settings, but not workouts.')&&mounted)await run(restoreProfile);},child:const PickText('Restore server profile')),
        action('Refresh server statistics',()async{requireAccount();stats=obj(await api.call('GET','/v1/analytics'));return 'Server statistics loaded.';}),
        if(stats!=null)Panel(child:PickText('${stats!['workouts']} workouts • ${stats!['made']}/${stats!['attempts']} shots • ${stats!['seconds']} seconds\nManual results, not competition verified.')),
      ],
      action('Manage active sessions',()async{final rows=objects(await api.call('GET','/v1/auth/sessions'));if(!mounted)return 'Sessions loaded.';final selected=await showDialog<String>(context:context,builder:(c)=>SimpleDialog(title:const PickText('Revoke another session'),children:[for(final row in rows)SimpleDialogOption(onPressed:row['current']==true?null:()=>Navigator.pop(c,row['id'] as String),child:PickText(row['current']==true?'Current session':"Session ${row['id'].toString().substring(0,8)}")),SimpleDialogOption(onPressed:()=>Navigator.pop(c),child:const PickText('Close'))]));if(selected==null)return 'Sessions reviewed.';await api.call('DELETE','/v1/auth/sessions/$selected');return 'Session revoked.';}),
      action('Export server data',()async{final data=await api.call('GET','/v1/account/export');await Share.share(jsonEncode(data));return 'Export opened.';}),
      action('Cloud sign out',()async{await api.logout();stats=null;return 'Signed out. Local workouts kept.';}),
      OutlinedButton(onPressed:busy?null:()async{if(await confirm(c,'Delete server account?','Permanently deletes the cloud account and server workouts. Local data is retained.')&&mounted)await run(()async{await api.call('DELETE','/v1/account');await api.forget();player.cloud.clear();stats=null;await persist();return 'Server account deleted. Local workouts kept.';});},child:const PickText('Delete cloud account')),
    ],
    gap(),PickText('${player.outbox.length} local pending operations'),const PickText('Sync runs only when requested. Offline workouts remain available. Conflicting server edits are not overwritten; review is required.'),
  ]))));
}
