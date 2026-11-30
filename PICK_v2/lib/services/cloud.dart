import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../domain/models.dart';

class CloudException implements Exception {
  final int status;
  final String message;
  CloudException(this.status, this.message);
  @override String toString() => message;
}

class PickCloud {
  static const _configured = String.fromEnvironment('PICK_API_URL');
  static const _secure = FlutterSecureStorage();
  static final _pending = <String,Future<void>>{};
  final String localId;
  Map<String,dynamic>? _session;
  PickCloud(this.localId);
  String get _key => 'pick.cloud.v1.$localId';
  String get base => _configured.isNotEmpty ? _configured : (Platform.isAndroid ? 'http://10.0.2.2:8000' : 'http://127.0.0.1:8000');
  bool get signedIn => _session != null;
  String? get account => _session?['user_id'] as String?;
  Future<void> load() async {
    final value = await _secure.read(key:_key);
    _session = value == null ? null : obj(jsonDecode(value));
  }
  Future<void> _save(Map<String,dynamic> session) async {
    await _secure.write(key:_key,value:jsonEncode(session));
    _session=session;
  }
  Future<void> forget() async {
    await _secure.delete(key:_key); _session=null;
  }
  Future<dynamic> _request(String method,String path,{Map<String,dynamic>? body,String? token}) async {
    final uri = Uri.parse('${base.replaceFirst(RegExp(r'/+$'), '')}/${path.replaceFirst(RegExp(r'^/+'), '')}');
    if(uri.scheme!='https' && !(kDebugMode && uri.scheme=='http' && ['10.0.2.2','127.0.0.1','localhost'].contains(uri.host))) {
      throw CloudException(0,'HTTPS is required outside local debug mode.');
    }
    final client=HttpClient()..connectionTimeout=const Duration(seconds:8);
    try {
      final req=await client.openUrl(method,uri).timeout(const Duration(seconds:10));
      req.followRedirects=false;
      req.headers.contentType=ContentType.json;
      if(token!=null)req.headers.set(HttpHeaders.authorizationHeader,'Bearer $token');
      if(body!=null)req.write(jsonEncode(body));
      final response=await req.close().timeout(const Duration(seconds:30));
      final raw=await utf8.decoder.bind(response).join().timeout(const Duration(seconds:30));
      dynamic decoded;
      try { decoded=jsonDecode(raw); } catch (_) { decoded=null; }
      if(response.statusCode<200||response.statusCode>=300){
        final detail=decoded is Map?decoded['detail']:null;
        throw CloudException(response.statusCode,detail is String?detail:'Server error ${response.statusCode}. Check input or server logs.');
      }
      return decoded;
    } on CloudException { rethrow; } catch (_) { throw CloudException(0,'Server unavailable. Your local data is unchanged.'); }
    finally {client.close(force:true);}
  }
  Future<dynamic> public(String method,String path,{Map<String,dynamic>? body}) => _request(method,path,body:body);
  Future<void> login(String email,String password,{String? expectedAccount}) async {
    final session=obj(await public('POST','/v1/auth/login',body:{'email':email,'password':password}));
    if(expectedAccount!=null&&session['user_id']!=expectedAccount){
      try { await _request('POST','/v1/auth/logout',token:session['access_token']); } catch (_) {}
      throw CloudException(409,'This local player is linked to a different cloud account. Select another local profile.');
    }
    await _save(session);
  }
  Future<dynamic> call(String method,String path,{Map<String,dynamic>? body}) async {
    final expected=account;
    final previous=_pending[localId]??Future<void>.value();
    final done=Completer<void>();_pending[localId]=done.future;
    try {
      await previous;await load();
      if(expected==null||account!=expected)throw CloudException(401,'Session changed. Sign in again.');
      return await _authorized(method,path,body:body);
    } finally {done.complete();if(identical(_pending[localId],done.future))_pending.remove(localId);}
  }
  Future<dynamic> _authorized(String method,String path,{Map<String,dynamic>? body}) async {
    if(_session==null)throw CloudException(401,'Sign in first.');
    try {return await _request(method,path,body:body,token:_session!['access_token']);}
    on CloudException catch(e){
      if(e.status!=401)rethrow;
      try {
        final next=obj(await public('POST','/v1/auth/refresh',body:{'token':_session!['refresh_token']}));
        await _save(next);
      } on CloudException catch(refreshError){if(refreshError.status==401)await forget();rethrow;}
      return _request(method,path,body:body,token:_session!['access_token']);
    }
  }
  Future<void> logout() async {await call('POST','/v1/auth/logout');await forget();}
  Future<List<Map<String,dynamic>>> workouts() async {
    final all=<Map<String,dynamic>>[];
    for(var offset=0;;offset+=100){
      final page=objects(await call('GET','/v1/workouts?offset=$offset&limit=100'));
      all.addAll(page); if(page.length<100)return all;
    }
  }
}

Map<String,dynamic> cloudWorkout(WorkoutResult w){
  final data=w.toJson();data['started']=w.started.toUtc().toIso8601String();
  data['shots']=w.shots.map((s)=>s.toJson()..['time']=s.time.toUtc().toIso8601String()).toList();
  data['visibility']='Private';return data;
}
Map<String,dynamic> cloudProfile(PlayerProfile p)=>p.toJson()..remove('id')..remove('privacy')..remove('avatar');
