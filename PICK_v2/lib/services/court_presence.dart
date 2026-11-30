import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import '../data/store.dart';
import '../domain/models.dart';
import 'cloud.dart';

Future<Position> courtPosition({bool request=false}) async {
  if(!await Geolocator.isLocationServiceEnabled()) throw CloudException(0,'Enable location services');
  var p=await Geolocator.checkPermission();
  if(p==LocationPermission.denied&&request)p=await Geolocator.requestPermission();
  if(p!=LocationPermission.whileInUse&&p!=LocationPermission.always)throw CloudException(0,'Location permission required');
  return Geolocator.getCurrentPosition(locationSettings:const LocationSettings(accuracy:LocationAccuracy.high,timeLimit:Duration(seconds:12)));
}

/// Global foreground observer. Consent belongs to a local player and linked account.
/// No tracking on launch unless explicitly opted in; no background permission.
class CourtPresenceTracker with WidgetsBindingObserver {
  final AppStore store;
  static const preference='CourtPresence';
  static const consentAccount='courtPresenceAccount';
  static bool optedIn(ProfileData p)=>p.preferences[preference]==true&&p.cloud['account']!=null&&p.cloud[consentAccount]==p.cloud['account'];
  static CourtPresenceTracker? current;
  Timer? timer; bool foreground=true,busy=false,closed=false;
  PickCloud? last;
  CourtPresenceTracker(this.store){
    current=this;foreground=WidgetsBinding.instance.lifecycleState==null||WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);store.addListener(changed);
    timer=Timer.periodic(const Duration(seconds:45),(_)=>unawaited(tick()));
    unawaited(tick());
  }
  ProfileData? get player=>store.active==null?null:store.data;
  bool allowed(ProfileData? p)=>!closed&&foreground&&p!=null&&(p.profile.age??0)>=18&&optedIn(p);
  bool valid(ProfileData p,String? id)=>allowed(player)&&identical(player,p)&&p.cloud['account']==id;
  Future<void> clear(PickCloud api) async {try{await api.call('DELETE','/v1/courts/presence');}catch(_){/* server lease expires */}}
  void changed(){
    final p=player;
    if(last!=null&&(!allowed(p)||p?.profile.id!=last!.localId||p?.cloud['account']!=last!.account)){
      final api=last!;last=null;unawaited(clear(api));
    }
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){foreground=state==AppLifecycleState.resumed;changed();if(foreground)unawaited(tick());}
  Future<void> tick() async {
    if(busy||!allowed(player))return;
    final p=player!;final account=p.cloud['account'] as String?;busy=true;
    PickCloud? api;
    try{
      api=PickCloud(p.profile.id);await api.load();
      if(!valid(p,account)||!api.signedIn||api.account!=account)return;
      last=api;
      final pos=await courtPosition();
      if(!valid(p,account))return;
      await api.call('PUT','/v1/courts/presence',body:{'lat':pos.latitude,'lon':pos.longitude,'accuracy':pos.accuracy,'consent':true});
      if(!valid(p,account))await clear(api);
    }catch(_){if(api!=null&&api.signedIn)await clear(api);}
    finally{busy=false;}
  }
  void dispose(){closed=true;timer?.cancel();store.removeListener(changed);WidgetsBinding.instance.removeObserver(this);changed();if(identical(current,this))current=null;}
}
