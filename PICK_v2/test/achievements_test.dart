import 'package:flutter_test/flutter_test.dart';
import 'package:pick_app/domain/achievements.dart';
import 'package:pick_app/domain/models.dart';

const drill = Drill('test', 'Test shooting', 'Shooting', 'Free Throw', 'Beginner', 5, 10, 'Test');
WorkoutResult workout(String id, DateTime date, {int attempts = 0, int made = 0, int seconds = 60, bool legacy = false}) => WorkoutResult(
  id: id, drill: drill, started: date, seconds: seconds, reps: 0, legacy: legacy,
  shots: List.generate(attempts, (i) => Shot(id: '$id-$i', made: i < made, time: date)),
);
AchievementPin pin(AchievementBoard board, String id) => board.pins.firstWhere((p) => p.definition.id == id);
void main() {
  test('empty board contains 12 locked pins; empty workout does not unlock', () {
    final b = AchievementBoard.fromWorkouts([workout('empty', DateTime(2026), seconds: 0)]);
    expect(b.total, 12); expect(b.earnedCount, 0);
  });
  test('attempts, made shots and dates are distinct; duplicates do not count', () {
    final a = workout('a', DateTime(2026, 1, 1), attempts: 600, made: 60);
    final b = workout('b', DateTime(2026, 1, 2), attempts: 400, made: 50);
    final board = AchievementBoard.fromWorkouts([b, a, a]);
    expect(pin(board, 'shots_1000').earned, true);
    expect(pin(board, 'shots_1000').progress, 1000);
    expect(pin(board, 'shots_1000').earnedAt, b.started);
    expect(pin(board, 'made_100').progress, 110);
    expect(pin(board, 'made_500').earned, false);
    expect(pin(board, 'sessions_10').progress, 2);
    final afterDelete = AchievementBoard.fromWorkouts([a]);
    expect(pin(afterDelete, 'shots_1000').earned, false);
  });
  test('best calendar streak spans month boundary and remains after break', () {
    final history = [for (var i = 0; i < 10; i++) workout('day$i', DateTime(2026, 1, 27 + i, 12)), workout('repeat', DateTime(2026, 1, 27, 14)), workout('break', DateTime(2026, 3, 1))];
    final board = AchievementBoard.fromWorkouts(history.reversed);
    expect(pin(board, 'streak_10').progress, 10);
    expect(pin(board, 'streak_10').earnedAt, DateTime(2026, 2, 5, 12));
    expect(pin(board, 'streak_30').earned, false);
  });
  test('legacy aggregate cannot earn consecutive shots; correction recomputes', () {
    final a = workout('a', DateTime(2026), attempts: 10, made: 10, legacy: true);
    final b = workout('b', DateTime(2026, 1, 2), attempts: 10, made: 10);
    expect(pin(AchievementBoard.fromWorkouts([a]), 'made_streak_10').earned, false);
    expect(pin(AchievementBoard.fromWorkouts([a,b]), 'made_streak_10').earned, true);
    final corrected = b.update(shots: [b.shots.first.flipped(), ...b.shots.skip(1)]);
    expect(pin(AchievementBoard.fromWorkouts([a,corrected]), 'made_streak_10').earned, false);
  });
}
