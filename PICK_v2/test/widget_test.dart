import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pick_app/main.dart';
import 'package:pick_app/domain/models.dart';
import 'package:pick_app/data/store.dart';
import 'package:pick_app/data/repository.dart';
void main(){testWidgets('home and five-tab navigation', (tester) async {final s=AppStore(MemoryRepository());await s.load();s.createProfile(PlayerProfile(name:'Test player',age:20));await tester.pumpWidget(PickApp(store:s));await tester.pumpAndSettle();expect(find.text('Ready to get better?'),findsOneWidget);await tester.tap(find.bySemanticsLabel('News slide 3'));await tester.pumpAndSettle();await tester.tap(find.text('EXPLORE ACTIVITIES'));await tester.pumpAndSettle();expect(find.text('Choose your next training.'),findsOneWidget);await tester.tap(find.byTooltip('Profile'));await tester.pumpAndSettle();expect(find.text('Skill Ratings'),findsOneWidget);await tester.pumpWidget(const SizedBox());await s.persist();s.dispose();});}
