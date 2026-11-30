import 'package:flutter/material.dart';
import '../domain/models.dart';
import 'design.dart';

DateTime localDay(DateTime value){final d=value.toLocal();return DateTime(d.year,d.month,d.day);}
DateTime calendarDay(DateTime base,int delta)=>DateTime(base.year,base.month,base.day+delta);
class ActivityDay {
  final DateTime date;final int count,seconds,attempts;
  const ActivityDay(this.date,this.count,this.seconds,this.attempts);
  int get intensity=>count==0?0:count==1?1:2;
}
List<ActivityDay> recentActivity(Iterable<WorkoutResult> workouts,DateTime now){
  final today=localDay(now);final grouped=<DateTime,List<WorkoutResult>>{};final seen=<String>{};
  for(final w in workouts){if(seen.add(w.id))grouped.putIfAbsent(localDay(w.started),()=>[]).add(w);}
  return List.generate(30,(i){final d=calendarDay(today,i-29);final ws=grouped[d]??[];return ActivityDay(d,ws.length,ws.fold<int>(0,(n,w)=>n+w.seconds),ws.fold<int>(0,(n,w)=>n+w.attempts));});
}
class ActivityCalendar extends StatelessWidget {
  final List<WorkoutResult> workouts;final DateTime? now;
  const ActivityCalendar(this.workouts,{super.key,this.now});
  static const colors=[Colors.white,Color(0xFFFFC99C),Color(0xFFFF6900)];
  static const en=['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  static const ru=['янв.','фев.','мар.','апр.','май','июн.','июл.','авг.','сент.','окт.','нояб.','дек.'];
  @override Widget build(BuildContext c){
    final days=recentActivity(workouts,now??DateTime.now());final first=days.first.date;final lead=first.weekday-1;final rows=(lead+days.length+6)~/7;final loc=MaterialLocalizations.of(c);final isRu=Localizations.localeOf(c).languageCode=='ru';final labels=isRu?['Пн','Вт','Ср','Чт','Пт','Сб','Вс']:['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];final total=days.fold<int>(0,(n,d)=>n+d.count);
    return Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const PickText('Recent activity calendar',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800)),gap(5),Text('${loc.formatShortDate(first)} – ${loc.formatShortDate(days.last.date)}',style:TextStyle(color:muted(c),fontSize:12)),gap(14),
      Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('$total',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900)),subtitle(c,'Workouts')])),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${days.where((d)=>d.count>0).length}/30',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900)),subtitle(c,'Active days')]))]),gap(16),
      LayoutBuilder(builder:(c,box){final cell=((box.maxWidth-6*6)/7).clamp(0.0,46.0).toDouble();return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Row(mainAxisSize:MainAxisSize.min,children:[for(var col=0;col<7;col++)Padding(padding:EdgeInsets.only(right:col==6?0:6),child:SizedBox(width:cell,child:Text(labels[col],textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:muted(c))))) ]),gap(8),for(var row=0;row<rows;row++)Padding(padding:const EdgeInsets.only(bottom:6),child:Row(mainAxisSize:MainAxisSize.min,children:[for(var col=0;col<7;col++)Padding(padding:EdgeInsets.only(right:col==6?0:6),child:_cell(c,row*7+col-lead,days,cell))]))]));}),gap(8),
      Wrap(spacing:12,runSpacing:8,children:[for(var i=0;i<3;i++)Row(mainAxisSize:MainAxisSize.min,children:[Container(width:12,height:12,decoration:BoxDecoration(color:colors[i],border:Border.all(color:i==0?lineColor(c):Colors.transparent),borderRadius:BorderRadius.circular(3))),const SizedBox(width:5),PickText(['No activity','One workout','Two or more'][i],style:TextStyle(fontSize:11,color:muted(c)))])])
    ]));
  }
  Widget _cell(BuildContext c,int index,List<ActivityDay> days,double size){if(index<0||index>=days.length)return SizedBox(width:size,height:size);final d=days[index];final label=MaterialLocalizations.of(c).formatFullDate(d.date);return Semantics(button:true,label:'$label: ${d.count} ${tr(c,'Workouts')}',child:InkWell(borderRadius:BorderRadius.circular(5),onTap:()=>showModalBottomSheet<void>(context:c,builder:(x)=>SafeArea(child:Padding(padding:const EdgeInsets.all(22),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(label,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:19)),gap(18),Row(children:[metric('${d.count}','Workouts'),metric(clock(d.seconds),'Time'),metric('${d.attempts}','Shots')]),gap(12)])))),child:Container(width:size,height:size,decoration:BoxDecoration(color:colors[d.intensity],border:Border.all(color:d.intensity==0?lineColor(c):Colors.transparent),borderRadius:BorderRadius.circular(7)),child:Center(child:Text('${d.date.day}',style:TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:d.intensity==2?Colors.white:const Color(0xFF51240D)))))));}
}
