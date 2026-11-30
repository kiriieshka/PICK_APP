import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pick_app/main.dart';
import 'package:pick_app/data/store.dart';
import 'package:pick_app/data/repository.dart';
import 'package:pick_app/domain/models.dart';
import 'package:pick_app/ui/home.dart';

void main() {
  testWidgets('home hides removed blocks, swipes news and opens pin board', (tester) async {
    final store = AppStore(MemoryRepository()); await store.load();
    store.createProfile(PlayerProfile(name: 'Hidden test name', nickname: 'hidden_handle', age: 20));
    await tester.pumpWidget(PickApp(store: store)); await tester.pumpAndSettle();
    expect(find.text('Hidden test name'), findsNothing);
    expect(find.text('FOR YOU'), findsNothing);
    expect(find.text('YOUR ACTIVITY'), findsNothing);
    expect(find.text('LATEST NEWS'), findsNothing);
    expect(find.text('TRAINING PROGRAMS'), findsNothing);
    expect(find.text('VIEW ACHIEVEMENTS'), findsOneWidget);
    await tester.drag(find.descendant(of: find.byType(HomeNewsCarousel), matching: find.byType(PageView)), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('EXPLORE BATTLES'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('News slide 1')); await tester.pumpAndSettle();
    await tester.tap(find.text('VIEW ACHIEVEMENTS')); await tester.pumpAndSettle();
    expect(find.text('Your pin board'), findsOneWidget);
    expect(find.text('0 / 12'), findsOneWidget);
    await tester.tap(find.text('First workout')); await tester.pumpAndSettle();
    expect(find.text('Complete your first workout.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox()); await store.persist(); store.dispose();
  });
}
