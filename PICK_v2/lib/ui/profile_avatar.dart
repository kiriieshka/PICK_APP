import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../data/store.dart';
import 'design.dart';

Uint8List? avatarBytes(String? value){
  if(value==null||value.length>1400000)return null;
  try{return base64Decode(value);}catch(_){return null;}
}

class ProfileAvatar extends StatefulWidget {
  final AppStore store;final String initials;
  const ProfileAvatar(this.store,this.initials,{super.key});
  @override State<ProfileAvatar> createState()=>_ProfileAvatarState();
}
class _ProfileAvatarState extends State<ProfileAvatar> {
  bool busy=false;
  Future<void> choose() async {
    final store=widget.store;final player=store.profile;
    final choice=await showModalBottomSheet<String>(context:context,builder:(c)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
      ListTile(leading:const Icon(Icons.photo_library_outlined),title:const PickText('Choose photo'),onTap:()=>Navigator.pop(c,'choose')),
      if(player.avatar!=null)ListTile(leading:const Icon(Icons.delete_outline),title:const PickText('Remove photo'),onTap:()=>Navigator.pop(c,'remove')),
      Padding(padding:const EdgeInsets.fromLTRB(20,0,20,16),child:subtitle(c,'Photo stays on this device.')),
    ])));
    if(choice==null||!mounted||store.active!=player.id)return;
    setState(()=>busy=true);
    final previous=player.avatar;
    try {
      String? next;
      if(choice=='choose'){
        final picked=await ImagePicker().pickImage(source:ImageSource.gallery,maxWidth:512,maxHeight:512,imageQuality:82,requestFullMetadata:false);
        if(picked==null)return;
        if(await picked.length()>12*1024*1024)throw FormatException('Image too large');
        final input=await picked.readAsBytes();
        final codec=await ui.instantiateImageCodec(input,targetWidth:320);
        try{final frame=await codec.getNextFrame();try{final data=await frame.image.toByteData(format:ui.ImageByteFormat.png);if(data==null||data.lengthInBytes>1024*1024)throw FormatException('Invalid image');next=base64Encode(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes));}finally{frame.image.dispose();}}finally{codec.dispose();}
      }
      if(!mounted||store.active!=player.id)return;
      player.avatar=next;try{await store.persistCloud();}catch(_){player.avatar=previous;store.changed();rethrow;}
    }catch(_){if(mounted)toast(context,'Could not save photo. Try another image.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext c){final bytes=avatarBytes(widget.store.profile.avatar);return Semantics(button:true,label:tr(c,'Change profile photo'),child:InkWell(onTap:busy?null:choose,borderRadius:BorderRadius.circular(50),child:SizedBox(width:86,height:86,child:Stack(children:[
    Positioned.fill(child:ClipOval(child:ColoredBox(color:panelColor(c),child:bytes==null?Center(child:Text(widget.initials,style:const TextStyle(fontSize:29,fontWeight:FontWeight.w800))):Image.memory(bytes,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Center(child:Text(widget.initials)))))),
    Positioned(right:0,bottom:0,child:Container(width:30,height:30,decoration:BoxDecoration(color:orange,shape:BoxShape.circle,border:Border.all(color:Theme.of(c).scaffoldBackgroundColor,width:2)),child:busy?const Padding(padding:EdgeInsets.all(6),child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Icon(Icons.camera_alt_outlined,size:15,color:Colors.white)))
  ]))));}
}
