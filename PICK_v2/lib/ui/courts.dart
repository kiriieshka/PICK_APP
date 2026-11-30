import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import '../data/store.dart';
import '../domain/models.dart';
import '../services/court_presence.dart';
import '../services/cloud.dart';
import 'design.dart';
import 'social_style.dart';
import 'priduroc.dart';

class CourtsPage extends StatefulWidget {
  final AppStore store;const CourtsPage(this.store,{super.key});
  @override State<CourtsPage> createState()=>_CourtsPageState();
}
class _CourtsPageState extends State<CourtsPage>{
  late final ProfileData player;bool admin=false,nearby=false,busy=false,more=false,consentBusy=false;String? error;
  Position? position;List<Map<String,dynamic>> rows=[];Timer? timer;final photos=<String,Future<Uint8List>>{};
  @override void initState(){super.initState();player=widget.store.data;load();timer=Timer.periodic(const Duration(seconds:15),(_){if(mounted&&ModalRoute.of(context)?.isCurrent==true&&!busy)load(quiet:true);});}
  @override void dispose(){timer?.cancel();super.dispose();}
  bool get attached=>widget.store.active==player.profile.id;
  Future<void> load({bool append=false,bool quiet=false})async{
    if(busy||!attached)return;busy=true;if(!quiet&&mounted)setState(()=>error=null);
    try{final api=await eventCloud(widget.store,player);final access=obj(await api.call('GET','/v1/courts/access'));final pos=nearby?position:null;
      // A quiet refresh also refreshes all pages the user has loaded, in batches.
      final desired=append?rows.length+20:quiet?rows.length.clamp(20,100).toInt():20;
      final result=<Map<String,dynamic>>[];var hasMore=false;
      for(var offset=append?rows.length:0;;){
        final data=obj(await api.call('POST','/v1/courts/search',body:{'offset':offset,'limit':20,if(pos!=null)'position':{'lat':pos.latitude,'lon':pos.longitude}}));
        final batch=objects(data['items']);result.addAll(batch);hasMore=data['more']==true;offset+=batch.length;if(!hasMore||offset>=desired||batch.isEmpty)break;
      }
      if(!mounted||!attached)return;setState((){admin=access['admin']==true;rows=append?[...rows,...result]:result;more=hasMore;error=null;});
    }catch(e){if(mounted)setState(()=>error=e.toString());}finally{busy=false;if(mounted)setState((){});}
  }
  Future<void> changeMode(bool value)async{
    if(busy)return;
    if(value){try{final p=await courtPosition(request:true);if(!mounted)return;position=p;}catch(e){if(mounted)setState(()=>error=e.toString());return;}}
    if(!mounted)return;setState(()=>nearby=value);await load();
  }
  Future<void> consent(bool value)async{
    if(consentBusy||!attached)return;setState(()=>consentBusy=true);
    try{
      if(value){final ok=await confirm(context,'Share anonymous court presence?','While PICK is open, your GPS is used to count you at a nearby court. Others see only an approximate player count, never your name or coordinates. You can turn this off anytime.');if(!ok||!mounted)return;
        await eventCloud(widget.store,player);await courtPosition(request:true);if(!mounted||!attached)return;
      }
      player.preferences[CourtPresenceTracker.preference]=value;if(value){player.cloud[CourtPresenceTracker.consentAccount]=player.cloud['account'];}else{player.cloud.remove(CourtPresenceTracker.consentAccount);}widget.store.changed();
      if(value){await CourtPresenceTracker.current?.tick();}else{try{final api=await eventCloud(widget.store,player);await api.call('DELETE','/v1/courts/presence');}catch(_){/* lease expires */}}
      if(mounted)await load();
    }catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>consentBusy=false);}
  }
  Future<Uint8List> picture(String id)async{final api=await eventCloud(widget.store,player);final r=obj(await api.call('GET','/v1/courts/$id/photo'));return base64Decode(r['photo'] as String);}
  Future<void> remove(Map<String,dynamic> court)async{
    if(!await confirm(context,'Remove court?','The court and its current player count will be removed.'))return;
    if(!mounted)return;try{final api=await eventCloud(widget.store,player);await api.call('DELETE','/v1/courts/${court['id']}');photos.remove(court['id']);await load();}catch(e){if(mounted)setState(()=>error=e.toString());}
  }
  Widget card(BuildContext c,Map<String,dynamic> court){final id=court['id'].toString();final players=(court['players'] as num? ??0).toInt();final dist=court['distance_m'] as num?;return Padding(padding:const EdgeInsets.only(bottom:14),child:Material(color:panelColor(c),borderRadius:BorderRadius.circular(20),clipBehavior:Clip.antiAlias,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Stack(children:[AspectRatio(aspectRatio:16/9,child:FutureBuilder<Uint8List>(future:photos.putIfAbsent(id,()=>picture(id)),builder:(c,s)=>s.hasData?Image.memory(s.data!,fit:BoxFit.cover):Container(color:lineColor(c),child:Center(child:Icon(Icons.sports_basketball,color:accentText(c),size:50))))),Positioned(left:12,top:12,child:Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:7),decoration:BoxDecoration(color:const Color(0xDD151515),borderRadius:BorderRadius.circular(30)),child:Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.circle,color:players>0?const Color(0xFF61D583):Colors.grey,size:10),const SizedBox(width:7),Text('$players ${tr(c,'players now')}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800))]))) ]),Padding(padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Expanded(child:Text(court['name'].toString(),style:const TextStyle(fontWeight:FontWeight.w900,fontSize:19))),if(admin)IconButton(tooltip:tr(c,'Remove court?'),onPressed:busy?null:()=>remove(court),icon:const Icon(Icons.delete_outline))]),gap(6),Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(Icons.place_outlined,color:accentText(c),size:19),const SizedBox(width:6),Expanded(child:Text(court['address'].toString(),style:TextStyle(color:muted(c))))]),if(dist!=null)...[gap(8),Text(dist<1000?'${dist.round()} ${tr(c,'m away')}':'${(dist/1000).toStringAsFixed(1)} ${tr(c,'km away')}',style:TextStyle(color:accentText(c),fontWeight:FontWeight.w700))]]) )])));}
  @override Widget build(BuildContext c)=>PickPage('Courts',[
    if(admin)...[socialButton('Add court',busy?null:()async{await Navigator.of(c).push(MaterialPageRoute<void>(builder:(_)=>CourtEditor(widget.store)));if(mounted)load();},icon:Icons.add_location_alt_outlined),gap()],
    SocialCard(child:SwitchListTile(contentPadding:EdgeInsets.zero,title:const PickText('Count me at a court'),subtitle:const PickText('Optional, only while PICK is open. No player names are shown.'),value:CourtPresenceTracker.optedIn(player),onChanged:consentBusy?null:consent)),gap(14),
    Row(children:[Expanded(child:nearby?OutlinedButton(onPressed:busy?null:()=>changeMode(false),child:const PickText('All courts')):FilledButton(onPressed:busy?null:()=>changeMode(false),child:const PickText('All courts'))),const SizedBox(width:10),Expanded(child:nearby?FilledButton(onPressed:busy?null:()=>changeMode(true),child:const PickText('Nearby')):OutlinedButton(onPressed:busy?null:()=>changeMode(true),child:const PickText('Nearby')))]),gap(8),
    subtitle(c,'Live counts are estimates, not the total number of people on court.'),gap(12),if(busy)const LinearProgressIndicator(),if(error!=null)...[PickText(error!),OutlinedButton(onPressed:busy?null:()=>load(),child:const PickText('Retry'))],
    if(rows.isEmpty&&!busy&&error==null)socialEmpty(c,Icons.sports_basketball_outlined,'No courts added yet.','An administrator can add courts to the directory.'),for(final x in rows)card(c,x),if(more)OutlinedButton(onPressed:busy?null:()=>load(append:true),child:const PickText('Load more')),
  ]);
}
class CourtEditor extends StatefulWidget{
  final AppStore store;const CourtEditor(this.store,{super.key});
  @override State<CourtEditor> createState()=>_CourtEditorState();
}
class _CourtEditorState extends State<CourtEditor>{
  final name=TextEditingController(),address=TextEditingController(),lat=TextEditingController(),lon=TextEditingController();late final ProfileData player;Uint8List? bytes;bool busy=false;String? error;
  @override void initState(){super.initState();player=widget.store.data;}
  @override void dispose(){for(final t in [name,address,lat,lon])t.dispose();super.dispose();}
  Future<void> locate()async{setState(()=>busy=true);try{final p=await courtPosition(request:true);if(!mounted)return;if(p.accuracy>35)throw CloudException(0,'Location accuracy is too low');lat.text=p.latitude.toStringAsFixed(6);lon.text=p.longitude.toStringAsFixed(6);}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}}
  Future<void> choose()async{try{final f=await ImagePicker().pickImage(source:ImageSource.gallery,maxWidth:1200,maxHeight:1200,imageQuality:75);if(f==null)return;final b=await f.readAsBytes();if(b.length>1000000)throw CloudException(0,'Choose a valid court photo under 1 MB');if(mounted)setState(()=>bytes=b);}catch(e){if(mounted)setState(()=>error=e.toString());}}
  Future<void> submit()async{
    final a=double.tryParse(lat.text.replaceAll(',','.')),b=double.tryParse(lon.text.replaceAll(',','.'));if(name.text.trim().isEmpty||address.text.trim().isEmpty||a==null||b==null||!a.isFinite||!b.isFinite||a.abs()>90||b.abs()>180||bytes==null){setState(()=>error='Enter a name, address, valid coordinates and photo.');return;}
    setState((){busy=true;error=null;});try{final api=await eventCloud(widget.store,player);await api.call('POST','/v1/courts',body:{'name':name.text.trim(),'address':address.text.trim(),'lat':a,'lon':b,'photo':base64Encode(bytes!)});if(mounted)Navigator.pop(context);}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  Widget field(BuildContext c,TextEditingController ctrl,String label,{bool number=false})=>Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:ctrl,enabled:!busy,keyboardType:number?const TextInputType.numberWithOptions(decimal:true,signed:true):TextInputType.text,decoration:InputDecoration(labelText:tr(c,label))));
  @override Widget build(BuildContext c)=>PickPage('Add court',[
    if(bytes!=null)ClipRRect(borderRadius:BorderRadius.circular(18),child:AspectRatio(aspectRatio:16/9,child:Image.memory(bytes!,fit:BoxFit.cover))),gap(),OutlinedButton.icon(onPressed:busy?null:choose,icon:const Icon(Icons.photo_library_outlined),label:const PickText('Choose court photo')),gap(),
    field(c,name,'Court name'),field(c,address,'Address'),subtitle(c,'Enter the court coordinates, or use GPS when you are standing on the court.'),gap(),field(c,lat,'Latitude',number:true),field(c,lon,'Longitude',number:true),OutlinedButton.icon(onPressed:busy?null:locate,icon:const Icon(Icons.my_location),label:const PickText('Use current location')),gap(),if(error!=null)PickText(error!),socialButton('Add court',busy?null:submit,icon:Icons.add_location_alt_outlined),
  ]);
}
