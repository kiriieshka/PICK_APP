import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pick_app/main.dart';
import 'package:pick_app/data/store.dart';
import 'package:pick_app/data/repository.dart';
import 'package:pick_app/domain/models.dart';

void main() {
  test('language is app-wide, persists, and preserves profile data', () async {
    final repo=MemoryRepository();
    final s=AppStore(repo); await s.load();
    expect(s.language,'en');
    s.createProfile(PlayerProfile(name:'Test player',age:20));
    final id=s.profile.id; s.data.coins=25;
    s.setLanguage('ru'); await s.persist();
    final restored=AppStore(repo); await restored.load();
    expect(restored.language,'ru'); expect(restored.profile.id,id);
    expect(restored.data.coins,25);
    restored.setLanguage('invalid'); expect(restored.language,'ru');
    restored.setLanguage('system'); await restored.persist();
    expect(repo.state['language'],'system');
    s.dispose(); restored.dispose();
  });
  testWidgets('profile tabs and Russian navigation labels', (tester) async {
    final s=AppStore(MemoryRepository()); await s.load();
    s.createProfile(PlayerProfile(name:'Test player',age:20)); s.setTab(4);
    await tester.pumpWidget(PickApp(store:s)); await tester.pumpAndSettle();
    expect(find.text('Skill Ratings'),findsOneWidget);
    await tester.tap(find.text('History')); await tester.pumpAndSettle();
    expect(find.text('Workout history'),findsOneWidget);
    await tester.tap(find.text('Player')); await tester.pumpAndSettle();
    expect(find.text('Edit profile'),findsOneWidget);
    await tester.tap(find.byTooltip('Settings')); await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Language'),200,scrollable:find.byType(Scrollable).last);
    await tester.tap(find.text('Language')); await tester.pumpAndSettle();
    await tester.tap(find.text('Русский')); await tester.pumpAndSettle();
    expect(s.language,'ru'); expect(find.text('Язык приложения'),findsOneWidget);
    await tester.pumpWidget(const SizedBox()); await s.persist(); s.dispose();
  });
}
