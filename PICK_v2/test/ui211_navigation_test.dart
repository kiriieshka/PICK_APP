import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pick_app/main.dart';
import 'package:pick_app/data/repository.dart';
import 'package:pick_app/data/store.dart';
import 'package:pick_app/domain/models.dart';

void main(){
 testWidgets('tab tap resets nested route and edge swipe returns to previous tab',(tester)async{
  final s=AppStore(MemoryRepository());await s.load();s.createProfile(PlayerProfile(name:'Test player',age:25));
  await tester.pumpWidget(PickApp(store:s));await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Profile'));await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Settings'));await tester.pumpAndSettle();
  expect(find.text('Settings'),findsOneWidget);
  await tester.tap(find.byTooltip('Home'));await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Profile'));await tester.pumpAndSettle();
  expect(find.byTooltip('Settings'),findsOneWidget);expect(find.text('Settings'),findsNothing);
  await tester.drag(find.byKey(const ValueKey('pick-back-edge')),const Offset(115,0));await tester.pumpAndSettle();expect(s.tab,0);
  await tester.tap(find.byTooltip('Community'));await tester.pumpAndSettle();
  expect(find.text('Friends'),findsOneWidget);expect(find.text('Find players'),findsNothing);expect(find.text('Blocked players'),findsNothing);
  await tester.pumpWidget(const SizedBox());await s.persist();s.dispose();
 });
}
