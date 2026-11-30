import 'package:flutter/material.dart';
import 'design.dart';

/// Original vector artwork, no external imagery or network dependency.
class SportPoster extends StatelessWidget {
  final bool team;
  const SportPoster({super.key,this.team=false});
  @override Widget build(BuildContext c)=>ClipRRect(borderRadius:BorderRadius.circular(24),child:Container(
    constraints:const BoxConstraints(minHeight:190),
    decoration:const BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF171717),Color(0xFF42200C),Color(0xFF9E3600)])),
    child:Stack(children:[Positioned.fill(child:CustomPaint(painter:_CourtPosterPainter(team))),Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('PICK / ${team?'CREW':'COMPETE'}',style:const TextStyle(color:Color(0xFFFFA66C),fontSize:11,fontWeight:FontWeight.w800,letterSpacing:1.8)),gap(12),FractionallySizedBox(widthFactor:.68,child:PickText(team?'Better together.':'Own the court.',style:const TextStyle(fontSize:32,height:1.02,fontWeight:FontWeight.w900,color:Colors.white))),gap(14),FractionallySizedBox(widthFactor:.68,child:PickText(team?'Build your basketball crew.':'Train. Challenge. Improve.',style:const TextStyle(fontSize:13,color:Color(0xFFFFDCC3),fontWeight:FontWeight.w600))) ]))])));
}
class _CourtPosterPainter extends CustomPainter {
  final bool team;
  _CourtPosterPainter(this.team);
  @override void paint(Canvas canvas,Size size){
    final w=size.width,h=size.height;final line=Paint()..color=const Color(0x33FFB67A)..style=PaintingStyle.stroke..strokeWidth=1.4;
    final court=Rect.fromLTWH(w*.50,h*.06,w*.60,h*.88);canvas.drawRRect(RRect.fromRectAndRadius(court,const Radius.circular(8)),line);canvas.drawLine(Offset(w*.80,0),Offset(w*.80,h),line);canvas.drawCircle(Offset(w*.80,h*.5),h*.34,line);
    if(team){final hoop=Paint()..color=const Color(0xFFFFAD65)..style=PaintingStyle.stroke..strokeWidth=3;canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w*.70,h*.12,w*.24,h*.26),const Radius.circular(4)),hoop);canvas.drawOval(Rect.fromCenter(center:Offset(w*.82,h*.39),width:w*.20,height:h*.08),hoop);for(var i=0;i<5;i++){final x=w*(.73+i*.045);canvas.drawLine(Offset(x,h*.42),Offset(w*.82+(x-w*.82)*.5,h*.56),line);}}
    final center=Offset(w*.94,team ? h*.85 : h*.58),radius=h*(team ? .32 : .40);final ball=Rect.fromCircle(center:center,radius:radius);
    canvas.drawCircle(center,radius,Paint()..shader=const RadialGradient(center:Alignment(-.45,-.55),colors:[Color(0xFFFFB763),Color(0xFFF16A0D),Color(0xFF8C2604)]).createShader(ball));
    canvas.save();canvas.clipPath(Path()..addOval(ball));canvas.translate(center.dx,center.dy);canvas.rotate(-.42);final seam=Paint()..color=const Color(0xFF50210E)..style=PaintingStyle.stroke..strokeWidth=3;canvas.drawLine(Offset(-radius,0),Offset(radius,0),seam);canvas.drawLine(Offset(0,-radius),Offset(0,radius),seam);canvas.drawOval(Rect.fromCenter(center:Offset(-radius,0),width:radius*1.3,height:radius*2.05),seam);canvas.drawOval(Rect.fromCenter(center:Offset(radius,0),width:radius*1.3,height:radius*2.05),seam);canvas.restore();
  }
  @override bool shouldRepaint(covariant _CourtPosterPainter oldDelegate)=>oldDelegate.team!=team;
}
