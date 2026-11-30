import 'package:flutter/material.dart';
import 'design.dart';

/// Presentation components used by the social and competition screens.
class SocialCard extends StatelessWidget {
  final Widget child; final VoidCallback? onTap;
  const SocialCard({super.key, required this.child, this.onTap});
  @override Widget build(BuildContext c)=>Material(color:panelColor(c),borderRadius:BorderRadius.circular(20),clipBehavior:Clip.antiAlias,child:InkWell(onTap:onTap,child:Padding(padding:const EdgeInsets.all(16),child:child)));
}
class SocialAvatar extends StatelessWidget {
  final String name; final bool active; final double size;
  const SocialAvatar(this.name,{super.key,this.active=false,this.size=46});
  @override Widget build(BuildContext c)=>Container(width:size,height:size,decoration:BoxDecoration(shape:BoxShape.circle,color:active?orange:lineColor(c)),child:Icon(Icons.person_outline_rounded,size:size*.55,color:active?Colors.white:Theme.of(c).colorScheme.onSurface));
}
Widget socialRow(BuildContext c,IconData icon,String title,{String? sub,VoidCallback? onTap,Widget? trailing})=>Padding(padding:const EdgeInsets.only(bottom:10),child:SocialCard(onTap:onTap,child:Row(children:[Icon(icon,color:accentText(c),size:26),const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[PickText(title,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),if(sub!=null)...[gap(3),subtitle(c,sub)]])),if(trailing!=null)trailing else if(onTap!=null)const Icon(Icons.chevron_right_rounded)])));
Widget socialButton(String label,VoidCallback? onPressed,{IconData? icon})=>SizedBox(width:double.infinity,child:FilledButton(onPressed:onPressed,style:FilledButton.styleFrom(backgroundColor:const Color(0xFFDA4900),minimumSize:const Size(0,52),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18))),child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[if(icon!=null)...[Icon(icon,size:20),const SizedBox(width:8)],Flexible(child:PickText(label,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800),textAlign:TextAlign.center))])));
Widget socialEmpty(BuildContext c,IconData icon,String title,String description)=>SocialCard(child:Column(children:[Icon(icon,color:accentText(c),size:40),gap(12),PickText(title,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800),textAlign:TextAlign.center),gap(6),PickText(description,style:TextStyle(color:muted(c)),textAlign:TextAlign.center)]));
String scorePercent(Map<String,dynamic>? e){final n=e?['attempts'];final m=e?['made'];return n is num&&m is num&&n>0?'${(100*m/n).round()}%':'—';}
String roleLabel(dynamic r)=>switch(r){'owner'=>'Owner','admin'=>'Admin','coach'=>'Coach','player'=>'Player',_=>r.toString()};
