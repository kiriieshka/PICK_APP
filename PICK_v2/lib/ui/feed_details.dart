import 'package:flutter/material.dart';
import '../domain/models.dart';
import '../services/cloud.dart';
import 'court.dart';
import 'design.dart';

class FeedDetails extends StatefulWidget {
  final PickCloud api;final String postId;
  const FeedDetails({super.key,required this.api,required this.postId});
  @override State<FeedDetails> createState()=>_FeedDetailsState();
}
class _FeedDetailsState extends State<FeedDetails> {
  late Future<Map<String,dynamic>> result;
  @override void initState(){super.initState();load();}
  void load(){result=widget.api.call('GET','/v1/social/posts/${widget.postId}/detail').then(obj);}
  @override Widget build(BuildContext c)=>FutureBuilder<Map<String,dynamic>>(future:result,builder:(c,s){
    if(s.connectionState!=ConnectionState.done)return const Padding(padding:EdgeInsets.all(16),child:Center(child:CircularProgressIndicator()));
    if(s.hasError)return Column(children:[const PickText('Workout details unavailable'),TextButton(onPressed:()=>setState(load),child:const PickText('Retry'))]);
    final d=s.data!;final shots=objects(d['shots']??[]).map((p)=>Shot(made:p['made']==true,x:(p['x'] as num).toDouble(),y:(p['y'] as num).toDouble())).toList();
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[metric('${d['made']}','Made'),metric('${d['missed']}','Missed'),metric(clock(d['seconds'] as int),'Time')]),
      if(d['details_available']==true)...[gap(12),Row(children:[metric('${d['reps']}','Reps'),metric(d['best_streak']?.toString()??'—','Best streak')]),gap(12),PickText('${tr(c,d['category'].toString())} · ${tr(c,d['skill'].toString())}'),gap(12),const PickText('Shot chart',style:TextStyle(fontWeight:FontWeight.w800)),gap(8),
      if(shots.isEmpty)subtitle(c,'No recorded shot positions.')else ...[Court(shots:shots,onShot:(s)=>toast(c,s.made?'Made':'Missed')),gap(8),Wrap(spacing:12,children:[const PickText('Made',style:TextStyle(color:Color(0xFF159D58))),const PickText('Missed',style:TextStyle(color:Color(0xFFE53935))),Text('${shots.length}/${d['attempts']}')]),subtitle(c,'Manually recorded positions, not GPS or AI measurements.')],
      if(d['details_shared']!=true)subtitle(c,'Only you can see these details. Republish to share them.')
      ]else ...[gap(8),subtitle(c,'The author shared only a workout summary.')],
    ]);
  });
}
