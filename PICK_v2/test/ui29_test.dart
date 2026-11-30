import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pick_app/domain/models.dart';
import 'package:pick_app/domain/catalog.dart';
import 'package:pick_app/ui/activity_calendar.dart';
import 'package:pick_app/services/cloud.dart';
import 'package:pick_app/data/store.dart';
import 'package:pick_app/data/repository.dart';
import 'package:pick_app/ui/settings.dart';
void main(){
  test('30 days, local date, intensity and deduplication',(){
    final now=DateTime(2026,11,28,12);WorkoutResult w(DateTime day)=>WorkoutResult(drill:catalog.first,started:day,seconds:30,reps:0,shots:[]);
    final a=w(now);final b=w(now);final c=w(DateTime(2026,11,27));final old=w(DateTime(2026,10,29));
    final days=recentActivity([a,a,b,c,old],now);expect(days.length,30);expect(days.first.date,DateTime(2026,10,30));expect(days.last.intensity,2);expect(days.last.seconds,60);expect(days[28].intensity,1);expect(days.first.intensity,0);
  });
  test('avatar persists locally and is not sent to private API',(){final p=PlayerProfile(name:'Player',avatar:'abc');expect(PlayerProfile.fromJson(p.toJson()).avatar,'abc');expect(cloudProfile(p).containsKey('avatar'),false);});
  testWidgets('theme choices persist', (tester)async{final repo=MemoryRepository();final store=AppStore(repo);await store.load();await tester.pumpWidget(MaterialApp(home:AppearancePage(store)));await tester.tap(find.text('Dark theme'));await tester.pumpAndSettle();await store.persist();expect(store.theme,ThemeMode.dark);final restored=AppStore(repo);await restored.load();expect(restored.theme,ThemeMode.dark);});
}
