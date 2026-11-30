import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pick_app/data/repository.dart';
import 'package:pick_app/data/store.dart';
import 'package:pick_app/domain/catalog.dart';
import 'package:pick_app/domain/models.dart';
import 'package:pick_app/ui/training_gallery.dart';
import 'package:pick_app/ui/workouts.dart';
import 'package:pick_app/ui/design.dart';

void main(){
 test('every catalog exercise has one category position and a stable unique ID',(){
  expect(catalog.length,53);expect(catalog.map((d)=>d.id).toSet().length,53);
  expect(trainingCategories.length,7);
  for(final cat in trainingCategories.skip(1)){
   final ids=[cat.heroId,for(final group in cat.groups)...group.ids];
   expect(ids.toSet().length,ids.length);
   expect(ids.toSet(),catalog.where((d)=>d.category==cat.name).map((d)=>d.id).toSet());
  }
 });
 test('favorites and recent drills reflect only real profile data',()async{
  final s=AppStore(MemoryRepository());await s.load();s.createProfile(PlayerProfile(name:'Test'));
  expect(recentTrainingDrills(s),isEmpty);expect(savedTrainingDrills(s),isEmpty);
  final d=catalog.first; final other=catalog[1];
  WorkoutResult workout(Drill drill,int day)=>WorkoutResult(drill:drill,started:DateTime(2026,1,day),seconds:30,reps:0,shots:[Shot(made:true)]);
  s.data.workouts.addAll([workout(d,1),workout(other,2),workout(d,3)]);
  expect(recentTrainingDrills(s).map((d)=>d.id).toList(),[d.id,other.id]);
  s.toggleFavorite(d.id);expect(savedTrainingDrills(s).single.id,d.id);
  s.toggleFavorite(d.id);expect(savedTrainingDrills(s),isEmpty);
  await s.persist();s.dispose();
 });
 testWidgets('category opens, heart saves and close returns to root',(tester)async{
  final s=AppStore(MemoryRepository());await s.load();s.createProfile(PlayerProfile(name:'Test'));
  await tester.pumpWidget(MaterialApp(theme:pickTheme(Brightness.dark),home:Scaffold(body:WorkoutsPage(s))));
  await tester.pumpAndSettle();
  final rootCard=find.byKey(const ValueKey('training-category-Shooting'));
  expect(find.descendant(of:rootCard,matching:find.byType(OrangeIcon)),findsOneWidget);
  expect(find.descendant(of:rootCard,matching:find.byType(Image)),findsNothing);
  await tester.tap(rootCard);await tester.pumpAndSettle();
  expect(find.text('Shooting workout'),findsOneWidget);
  expect(find.byWidgetPredicate((w)=>w is Image && w.image is AssetImage && (w.image as AssetImage).assetName=='assets/training/shooting.webp'),findsOneWidget);
  await tester.ensureVisible(find.byTooltip('Save exercise').first);await tester.tap(find.byTooltip('Save exercise').first);await tester.pumpAndSettle();
  expect(s.data.favorites,contains('daily'));
  await tester.tap(find.byTooltip('Close category'));await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('training-category-Shooting')),findsOneWidget);
  expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());await s.persist();s.dispose();
 });
}
