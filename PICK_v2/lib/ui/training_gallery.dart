import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/store.dart';
import '../domain/models.dart';
import 'design.dart';
import 'training.dart';

typedef OpenSeries = void Function(BuildContext, String, List<String>);

class TrainingGroup {
  final String title;
  final List<String> ids;
  const TrainingGroup(this.title, this.ids);
}
class TrainingCategory {
  final String name, description, heroSection, heroTitle, heroDescription, heroId;
  final Color color;
  final IconData icon;
  final List<TrainingGroup> groups;
  const TrainingCategory(this.name, this.description, this.color, this.icon,
      {this.heroSection='', this.heroTitle='', this.heroDescription='', this.heroId='', this.groups=const []});
}
const trainingCategories = <TrainingCategory>[
  TrainingCategory('Favorites','Quick access to recent, saved and custom activities.',Color(0xFFFFAD26),Icons.favorite_border_rounded),
  TrainingCategory('Shooting','Improve your release, accuracy and range from every spot on the court.',Color(0xFFEF6559),Icons.adjust_rounded,
    heroSection:'Shot tracking',heroTitle:'Shooting workout',heroDescription:'Record shots and accuracy in your own drills.',heroId:'daily',groups:[
      TrainingGroup('Form & close range',['form_line','close']),TrainingGroup('Mid-range drills',['mid','pull','five']),TrainingGroup('Three-point drills',['three','catch','corner_three']),TrainingGroup('Free throws & accuracy',['free','accuracy','streak']),TrainingGroup('Timed & advanced',['timed','advanced'])]),
  TrainingCategory('Ball Handling','Build control with both hands, change pace and create space.',Color(0xFF45B89C),Icons.sports_basketball_outlined,
    heroSection:'Dribble tracking',heroTitle:'Dribble workout',heroDescription:'Count controlled dribbles at your own pace.',heroId:'stationary',groups:[
      TrainingGroup('Ball control',['right','left','pound']),TrainingGroup('Change of direction',['cross','legs','behind','combo','hesitation']),TrainingGroup('Speed & reaction',['speed','reactball'])]),
  TrainingCategory('Finishing','Finish confidently near the rim with either hand and from different angles.',Color(0xFFFF8B4F),Icons.sports_basketball_rounded,
    heroSection:'Shot tracking',heroTitle:'Finishing workout',heroDescription:'Practice layups and record makes and misses.',heroId:'layup',groups:[
      TrainingGroup('Layup fundamentals',['mikan','weak_finish','power_finish']),TrainingGroup('Advanced finishes',['reverse','floater','eurostep'])]),
  TrainingCategory('Agility','Develop quick feet, balance and explosive movement.',Color(0xFF9A79F7),Icons.directions_run_rounded,
    heroSection:'Rep tracking',heroTitle:'Footwork workout',heroDescription:'Track completed movements and elapsed time.',heroId:'cone',groups:[
      TrainingGroup('Defensive footwork',['slides','closeout','lane']),TrainingGroup('Speed & endurance',['shuttle','sprint']),TrainingGroup('Jump & balance',['jump','lateral_hop'])]),
  TrainingCategory('Reaction','Read signals, respond quickly and improve coordination.',Color(0xFF58BFE3),Icons.bolt_rounded,
    heroSection:'Rep tracking',heroTitle:'Reaction workout',heroDescription:'Practice with a partner and count correct responses.',heroId:'signal',groups:[
      TrainingGroup('Visual cues',['ordered_reaction','color_cue']),TrainingGroup('Partner reaction',['mirror','coord']),TrainingGroup('Ball reaction',['react'])]),
  TrainingCategory('Conditioning','Build endurance, strength and core stability for the court.',Color(0xFFF1CF53),Icons.fitness_center_rounded,
    heroSection:'Rep tracking',heroTitle:'Freeform workout',heroDescription:'Count repetitions in your own physical training.',heroId:'body',groups:[
      TrainingGroup('Cardio',['interval','high_knees']),TrainingGroup('Strength',['squat','pushup']),TrainingGroup('Core & stability',['dead_bug','mountain'])]),
];
TrainingCategory trainingCategory(String name)=>trainingCategories.firstWhere((v)=>v.name==name,orElse:()=>trainingCategories.first);

// IDs refer to the current catalog. Historical workouts may reference deleted custom drills;
// preserve their saved drill snapshot for repeat training rather than losing the history.
List<Drill> recentTrainingDrills(AppStore store){
  final workouts=store.data.workouts.toList()..sort((a,b)=>b.started.compareTo(a.started));
  final seen=<String>{};
  return [for(final w in workouts) if(seen.add(w.drill.id)) store.findDrill(w.drill.id)??w.drill];
}
List<Drill> savedTrainingDrills(AppStore store){
  final seen=<String>{};
  final available={for(final d in recentTrainingDrills(store)) d.id:d,for(final d in store.drills) d.id:d};
  return [for(final id in store.data.favorites) if(seen.add(id)&&available.containsKey(id)) available[id]!];
}
Color categoryHeadingColor(BuildContext c,Color color)=>darkMode(c)?color:Color.lerp(color,Colors.black,.44)!;

class TrainingCategoryPage extends StatelessWidget {
  final AppStore store; final TrainingCategory category; final void Function(BuildContext) openCustom,openLibrary;
  final OpenSeries openSeries;
  const TrainingCategoryPage(this.store,this.category,{super.key,required this.openCustom,required this.openLibrary,required this.openSeries});
  @override Widget build(BuildContext c)=>ListenableBuilder(listenable:store,builder:(c,_){
    final favorite=category.name=='Favorites';
    final background=darkMode(c)?const Color(0xFF090909):const Color(0xFFFAFAFA);
    final entries=store.drills.where((d)=>d.category==category.name).toList();
    final known={category.heroId,for(final group in category.groups)...group.ids};
    final remaining=entries.where((d)=>!known.contains(d.id)).toList();
    final hero=store.findDrill(category.heroId);
    return Scaffold(backgroundColor:background,body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:720),child:CustomScrollView(key:PageStorageKey('category-${category.name}'),slivers:[
      SliverToBoxAdapter(child:_CategoryHeader(category:category)),
      if(favorite)...[
        SliverToBoxAdapter(child:_strip(c,'Recent workouts',recentTrainingDrills(store),empty:'No workouts yet. Your completed workouts will appear here.',showBest:true)),
        SliverToBoxAdapter(child:_strip(c,'Saved exercises',savedTrainingDrills(store),empty:'No saved exercises. Tap a heart on any card to save it.',showBest:true)),
        SliverToBoxAdapter(child:_strip(c,'Custom workouts',store.data.custom,empty:'No custom workouts yet. Create your own drill.')),
        SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,0,20,20),child:OutlinedButton.icon(onPressed:()=>openCustom(c),icon:const Icon(Icons.add),label:const PickText('Create custom workout')))),
        SliverToBoxAdapter(child:_strip(c,'Recommended for you',[store.recommendation])),
      ]else...[
        if(hero!=null)SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,10,20,28),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[_sectionTitle(c,category.heroSection),const SizedBox(height:12),_HeroWorkout(store,hero,category)]))),
        for(final group in category.groups)SliverToBoxAdapter(child:_strip(c,group.title,[for(final id in group.ids)if(store.findDrill(id)!=null)store.findDrill(id)!],series:true)),
        if(remaining.isNotEmpty)SliverToBoxAdapter(child:_strip(c,'More exercises',remaining,series:true)),
      ],
      SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,8,20,28),child:OutlinedButton.icon(onPressed:()=>openLibrary(c),icon:const Icon(Icons.search),label:const PickText('Browse exercises')))),
    ])))));
  });
  Widget _strip(BuildContext c,String title,List<Drill> drills,{String? empty,bool series=false,bool showBest=false}){
    final free=drills.where((d)=>!d.premium).toList();
    final canSeries=series&&free.length>1&&free.length==drills.length;
    final minutes=free.fold<int>(0,(n,d)=>n+d.minutes);
    return Padding(padding:const EdgeInsets.only(top:10,bottom:22),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Row(crossAxisAlignment:CrossAxisAlignment.center,children:[Expanded(child:_sectionTitle(c,title)),if(canSeries)TextButton(onPressed:()=>openSeries(c,title,free.map((d)=>d.id).toList()),style:TextButton.styleFrom(foregroundColor:categoryHeadingColor(c,category.color),padding:const EdgeInsets.symmetric(horizontal:4)),child:Row(mainAxisSize:MainAxisSize.min,children:[Column(crossAxisAlignment:CrossAxisAlignment.end,children:[const PickText('Open series',style:TextStyle(fontSize:12,fontWeight:FontWeight.w700)),Text('$minutes${tr(c,' min')}',style:TextStyle(color:muted(c),fontSize:11))]),const Icon(Icons.chevron_right,size:19)]))])),
      const SizedBox(height:10),
      if(drills.isEmpty)Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Panel(child:PickText(empty??'No matching exercises. Change the filters.',style:TextStyle(color:muted(c)))))
      else LayoutBuilder(builder:(c,b){final width=(b.maxWidth*.40).clamp(138.0,238.0).toDouble();final scale=MediaQuery.textScalerOf(c).scale(1).clamp(1.0,3.0).toDouble();return SizedBox(height:width*.74+66*scale,child:ListView.separated(padding:const EdgeInsets.symmetric(horizontal:20),scrollDirection:Axis.horizontal,itemCount:drills.length,separatorBuilder:(_,__)=>const SizedBox(width:10),itemBuilder:(c,i)=>SizedBox(width:width,child:_WorkoutCard(store,drills[i],showBest:showBest))));}),
    ]));
  }
}
Widget _sectionTitle(BuildContext c,String title)=>PickText(title,style:const TextStyle(fontSize:21,fontWeight:FontWeight.w800,letterSpacing:-.45));

class _CategoryHeader extends StatelessWidget {
  final TrainingCategory category;const _CategoryHeader({required this.category});
  @override Widget build(BuildContext c){final bg=darkMode(c)?const Color(0xFF090909):const Color(0xFFFAFAFA);return Stack(children:[
    Positioned.fill(child:ClipRect(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[darkMode(c)?const Color(0xFF222426):Color.lerp(bg,category.color,.13)!,bg])),child:Align(alignment:Alignment.topRight,child:Transform.translate(offset:const Offset(62,-25),child:Icon(category.icon,size:280,color:category.color.withOpacity(darkMode(c) ? 0.20 : 0.18))))))),
    Padding(padding:const EdgeInsets.fromLTRB(20,132,20,48),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[PickText(category.name,style:TextStyle(fontSize:34,fontWeight:FontWeight.w900,letterSpacing:-1.2,height:1.05,color:categoryHeadingColor(c,category.color))),const SizedBox(height:18),PickText(category.description,style:TextStyle(color:muted(c),fontSize:17,height:1.35))])),
    Positioned(top:12,right:18,child:IconButton.filledTonal(tooltip:tr(c,'Close category'),onPressed:()=>Navigator.of(c).maybePop(),icon:const Icon(Icons.close_rounded,size:28)))
  ]);}
}

class _FavoriteButton extends StatelessWidget {
  final AppStore store;final Drill drill;const _FavoriteButton(this.store,this.drill);
  @override Widget build(BuildContext c){final saved=store.data.favorites.contains(drill.id);return SizedBox(width:48,height:48,child:IconButton(tooltip:tr(c,saved?'Remove saved exercise':'Save exercise'),onPressed:()=>store.toggleFavorite(drill.id),style:IconButton.styleFrom(backgroundColor:Colors.black.withOpacity(.62),foregroundColor:saved?const Color(0xFFFFAD26):Colors.white),icon:Icon(saved?Icons.favorite_rounded:Icons.favorite_border_rounded,size:21)));}
}
// Reference crops are local preview artwork. They do not represent recorded metrics.
const _trainingPhotos = <String,String>{
  'daily':'shooting_thumb', 'form_line':'form', 'close':'form', 'mid':'mid', 'five':'mid',
  'stationary':'handling', 'reactball':'dribble_signal', 'react':'dribble_order', 'speed':'speed',
  'signal':'reaction', 'ordered_reaction':'ordered', 'color_cue':'reaction',
  'lateral_hop':'hop', 'jump':'jump', 'body':'fitness', 'interval':'cardio',
  'high_knees':'knees', 'pushup':'pushup',
};
class _DrillArtwork extends StatelessWidget {
  final Drill drill; final Color color; final bool hero;
  const _DrillArtwork(this.drill,this.color,{this.hero=false});
  @override Widget build(BuildContext c){
    final fallback=CustomPaint(painter:TrainingArt(drill.category,color,drill.id),child:const SizedBox.expand());
    final photo=hero&&drill.id=='daily'?'shooting':_trainingPhotos[drill.id];
    if(photo==null)return fallback;
    return Image.asset('assets/training/$photo.webp',fit:hero?BoxFit.fitWidth:BoxFit.cover,alignment:Alignment.topCenter,
      errorBuilder:(_,__,___)=>fallback,excludeFromSemantics:true);
  }
}
class _HeroWorkout extends StatelessWidget {
  final AppStore store;final Drill drill;final TrainingCategory category;const _HeroWorkout(this.store,this.drill,this.category);
  @override Widget build(BuildContext c)=>Material(color:Colors.black,borderRadius:BorderRadius.circular(15),clipBehavior:Clip.antiAlias,child:InkWell(onTap:()=>open(c,DrillDetail(store,drill)),child:Stack(children:[
    Positioned.fill(child:_DrillArtwork(drill,category.color,hero:true)),
    Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.transparent,Colors.black.withOpacity(.98)],stops:const [.38,1])))),
    Padding(padding:EdgeInsets.fromLTRB(17, (MediaQuery.sizeOf(c).width*.40).clamp(120.0,230.0).toDouble(),17,17),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[PickText(category.heroTitle,style:const TextStyle(fontSize:27,height:1.04,fontWeight:FontWeight.w900,letterSpacing:-.6,color:Colors.white)),const SizedBox(height:8),PickText(category.heroDescription,style:const TextStyle(color:Colors.white,fontSize:14,height:1.3)),const SizedBox(height:12),Row(children:[Icon(Icons.play_circle_fill,color:category.color,size:28),const SizedBox(width:6),Expanded(child:PickText('Manual tracking',style:TextStyle(color:category.color,fontWeight:FontWeight.w700,fontSize:12)))])])),
    Positioned(top:8,right:8,child:_FavoriteButton(store,drill)),
  ])));
}
class _WorkoutCard extends StatelessWidget {
  final AppStore store;final Drill drill;final bool showBest;const _WorkoutCard(this.store,this.drill,{required this.showBest});
  @override Widget build(BuildContext c){final cat=trainingCategory(drill.category);final results=store.data.workouts.where((w)=>w.drill.id==drill.id).toList();final best=results.fold<int>(0,(n,w)=>math.max(n,drill.shooting?w.made:w.reps));return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    AspectRatio(aspectRatio:1/.74,child:Material(color:const Color(0xFF1E2124),borderRadius:BorderRadius.circular(12),clipBehavior:Clip.antiAlias,child:Stack(children:[
      Positioned.fill(child:InkWell(onTap:()=>open(c,DrillDetail(store,drill)),child:_DrillArtwork(drill,cat.color))),
      Positioned(top:2,right:2,child:_FavoriteButton(store,drill)),
      if(drill.premium)const Positioned(bottom:7,left:7,child:Icon(Icons.lock,color:Colors.white,size:19)),
    ]))),
    const SizedBox(height:7),Expanded(child:InkWell(onTap:()=>open(c,DrillDetail(store,drill)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[PickText(drill.title,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:15,fontWeight:FontWeight.w800,height:1.15)),const SizedBox(height:3),Text(showBest&&results.isNotEmpty?'${tr(c,drill.shooting?'Best made':'Best reps')}: $best':'${tr(c,drill.difficulty)} · ${drill.minutes}${tr(c,' min')}',maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:11,color:muted(c),height:1.15,fontWeight:FontWeight.w600))]))),
  ]);}
}

/// Original vector illustrations. These are artwork, not photographs or detection output.
class TrainingArt extends CustomPainter {
  final String category,seed;final Color accent;final bool watermark;
  const TrainingArt(this.category,this.accent,this.seed,{this.watermark=false});
  @override void paint(Canvas canvas,Size size){
    final w=size.width,h=size.height;final rect=Offset.zero&size;
    final hash=seed.codeUnits.fold<int>(0,(a,b)=>(a*31+b)&0x7fffffff);
    final paint=Paint()..shader=LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color.lerp(const Color(0xFF171B20),accent,.16)!,const Color(0xFF101215),Color.lerp(const Color(0xFF151719),accent,.35)!]).createShader(rect);
    canvas.drawRect(rect,paint);
    canvas.save();canvas.scale(w/320,h/220);
    void line(Offset a,Offset b,Color color,double width){canvas.drawLine(a,b,Paint()..color=color..strokeWidth=width..strokeCap=StrokeCap.round);}
    final court=Paint()..color=accent.withOpacity(.18)..style=PaintingStyle.stroke..strokeWidth=1.6;
    canvas.drawCircle(const Offset(249,125),96,court);canvas.drawCircle(const Offset(249,125),70,court);
    for(int i=0;i<5;i++){line(Offset(12+i*62,220),Offset(80+i*47,140),accent.withOpacity(.14),1);}
    for(int i=0;i<4;i++){line(Offset(0,142+i*24),Offset(320,142+i*24),accent.withOpacity(.13),1);}
    final slash=Path()..moveTo(210,0)..lineTo(320,0)..lineTo(320,220)..lineTo(115,220)..close();canvas.drawPath(slash,Paint()..color=accent.withOpacity(.10));
    if(watermark||category=='Favorites'){
      final heart=Path()..moveTo(210,178)..cubicTo(174,151,108,109,108,62)..cubicTo(108,11,178,4,210,48)..cubicTo(242,4,312,11,312,62)..cubicTo(312,109,246,151,210,178)..close();canvas.drawPath(heart,Paint()..color=accent.withOpacity(.75)..style=PaintingStyle.stroke..strokeWidth=12);canvas.restore();return;
    }
    final shooting=category=='Shooting'||category=='Finishing';
    final finishing=category=='Finishing';
    final handling=category=='Ball Handling';
    final reaction=category=='Reaction';
    final fitness=category=='Conditioning';
    // Hoops and target graphics remain behind the athlete.
    if(shooting){line(const Offset(297,29),const Offset(297,135),accent.withOpacity(.45),4);canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(254,27,42,29),const Radius.circular(2)),Paint()..color=Colors.white.withOpacity(.52)..style=PaintingStyle.stroke..strokeWidth=2);canvas.drawOval(const Rect.fromLTWH(250,53,35,8),Paint()..color=accent..style=PaintingStyle.stroke..strokeWidth=2.5);}
    if(reaction){for(final (i,p) in [const Offset(93,56),const Offset(278,84),const Offset(267,168)].indexed){canvas.drawCircle(p,17,Paint()..color=accent.withOpacity(.2));canvas.drawCircle(p,13,Paint()..color=accent..style=PaintingStyle.stroke..strokeWidth=2);final tp=TextPainter(text:TextSpan(text:'${i+1}',style:TextStyle(color:accent,fontSize:14,fontWeight:FontWeight.w900)),textDirection:TextDirection.ltr)..layout();tp.paint(canvas,p-Offset(tp.width/2,tp.height/2));}}
    final skin=[const Color(0xFF9B684D),const Color(0xFFC28B67),const Color(0xFF714B39)][hash%3];
    final jersey=Color.lerp(accent,const Color(0xFF1A2026),.25)!;final shorts=const Color(0xFF333942);
    final outline=const Color(0xFF101216);final shadow=Color.lerp(skin,Colors.black,.28)!;
    void limb(List<Offset> points,Color color,double width){for(int i=1;i<points.length;i++){line(points[i-1],points[i],outline,width+4);line(points[i-1],points[i],color,width);}}
    void ball(Offset p,double r){canvas.drawCircle(p,r,Paint()..color=const Color(0xFFDE803E));final pen=Paint()..color=const Color(0xFF552C22)..style=PaintingStyle.stroke..strokeWidth=1.5;canvas.drawCircle(p,r,pen);canvas.drawLine(p-Offset(r,0),p+Offset(r,0),pen);canvas.drawArc(Rect.fromCircle(center:p,radius:r*.66),-math.pi/2,math.pi,false,pen);canvas.drawArc(Rect.fromCircle(center:p,radius:r*.66),math.pi/2,math.pi,false,pen);}
    // Pose changes by exercise type. Each point is in the 320 x 220 artwork coordinate space.
    final floorPose=fitness&&['pushup','dead_bug','mountain'].contains(seed);
    final head=floorPose?const Offset(244,145):finishing?const Offset(197,50):shooting?const Offset(179,54):handling?const Offset(193,64):const Offset(183,54);
    final neck=head+const Offset(0,17);
    final hip=floorPose?const Offset(173,164):handling?const Offset(183,133):const Offset(175,125);
    final shoulder=floorPose?const Offset(219,155):neck+const Offset(0,7);
    final leftShoulder=shoulder+const Offset(-15,0),rightShoulder=shoulder+const Offset(16,0);
    final knee1=floorPose?const Offset(129,175):handling?const Offset(145,163):const Offset(144,157);
    final foot1=floorPose?const Offset(94,187):const Offset(126,199);
    final knee2=floorPose?const Offset(147,184):finishing?const Offset(224,139):shooting?const Offset(206,155):const Offset(217,150);
    final foot2=floorPose?const Offset(121,195):finishing?const Offset(220,171):shooting?const Offset(194,199):const Offset(251,187);
    final elbow1=floorPose?const Offset(220,179):finishing?const Offset(153,101):shooting?const Offset(158,58):handling?const Offset(144,105):const Offset(128,99);
    final hand1=floorPose?const Offset(232,200):finishing?const Offset(137,118):shooting?const Offset(174,25):handling?const Offset(124,126):const Offset(102,79);
    final elbow2=floorPose?const Offset(248,179):finishing?const Offset(238,49):shooting?const Offset(207,53):handling?const Offset(238,111):const Offset(232,88);
    final hand2=floorPose?const Offset(252,199):finishing?const Offset(246,18):shooting?const Offset(197,23):handling?const Offset(254,139):const Offset(260,72);
    canvas.drawOval(Rect.fromCenter(center:const Offset(191,205),width:170,height:14),Paint()..color=Colors.black.withOpacity(.45));
    limb([hip,knee1],shorts,23);limb([knee1,foot1],shadow,12);limb([hip,knee2],shorts,24);limb([knee2,foot2],skin,13);
    line(foot1-const Offset(4,0),foot1-const Offset(16,-3),const Color(0xFFE6E8E9),10);line(foot2,foot2+const Offset(13,1),const Color(0xFFE6E8E9),10);
    limb([leftShoulder,elbow1,hand1],shadow,12);limb([rightShoulder,elbow2,hand2],skin,13);
    final torso=Path()..moveTo(leftShoulder.dx-5,leftShoulder.dy-5)..lineTo(rightShoulder.dx+4,rightShoulder.dy-3)..lineTo(hip.dx+15,hip.dy+4)..lineTo(hip.dx-14,hip.dy+4)..close();canvas.drawPath(torso,Paint()..color=jersey);canvas.drawPath(torso,Paint()..color=outline..style=PaintingStyle.stroke..strokeWidth=2);
    line(leftShoulder-const Offset(1,2),hip-const Offset(12,-2),Colors.white.withOpacity(.72),2);line(rightShoulder,hip+const Offset(11,2),accent,2);
    canvas.drawCircle(head,17,Paint()..color=outline);canvas.drawCircle(head,15,Paint()..color=skin);canvas.drawArc(Rect.fromCircle(center:head-const Offset(0,2),radius:15),math.pi,math.pi,false,Paint()..color=const Color(0xFF211B1A)..strokeWidth=6..style=PaintingStyle.stroke);
    if(shooting)ball(finishing?const Offset(249,16):const Offset(187,16),15);if(handling)ball(const Offset(260,161),22);if(reaction&&seed=='react')ball(const Offset(115,151),18);
    if(!shooting&&!handling&&!reaction){for(final x in [80.0,285.0]){final cone=Path()..moveTo(x-12,195)..lineTo(x,165)..lineTo(x+12,195)..close();canvas.drawPath(cone,Paint()..color=accent.withOpacity(.8));line(Offset(x-16,197),Offset(x+16,197),accent,3);}}
    canvas.restore();
  }
  @override bool shouldRepaint(covariant TrainingArt old)=>category!=old.category||accent!=old.accent||seed!=old.seed||watermark!=old.watermark;
}

