import 'models.dart';

/// Personal milestones derived from the current player's saved history.
/// Manual results count here, never in verified competitive rankings.
enum PinMetric { workouts, attempts, made, trainingDays, consecutiveMakes }

class PinDefinition {
  final String id, title, description;
  final PinMetric metric;
  final int target;
  const PinDefinition(this.id, this.title, this.description, this.metric, this.target);
}

const pinDefinitions = <PinDefinition>[
  PinDefinition('first_session', 'First workout', 'Complete your first workout.', PinMetric.workouts, 1),
  PinDefinition('sessions_10', '10 workouts', 'Complete 10 workouts.', PinMetric.workouts, 10),
  PinDefinition('sessions_50', '50 workouts', 'Complete 50 workouts.', PinMetric.workouts, 50),
  PinDefinition('shots_100', '100 shots', 'Record 100 shot attempts.', PinMetric.attempts, 100),
  PinDefinition('shots_500', '500 shots', 'Record 500 shot attempts.', PinMetric.attempts, 500),
  PinDefinition('shots_1000', '1,000 shots', 'Record 1,000 shot attempts.', PinMetric.attempts, 1000),
  PinDefinition('made_100', '100 made shots', 'Record 100 made shots.', PinMetric.made, 100),
  PinDefinition('made_500', '500 made shots', 'Record 500 made shots.', PinMetric.made, 500),
  PinDefinition('streak_3', '3 days in a row', 'Train on 3 consecutive calendar days.', PinMetric.trainingDays, 3),
  PinDefinition('streak_10', '10 days in a row', 'Train on 10 consecutive calendar days.', PinMetric.trainingDays, 10),
  PinDefinition('streak_30', '30 days in a row', 'Train on 30 consecutive calendar days.', PinMetric.trainingDays, 30),
  PinDefinition('made_streak_10', '10 in a row', 'Make 10 consecutive shots in one workout.', PinMetric.consecutiveMakes, 10),
];

class AchievementPin {
  final PinDefinition definition;
  final int progress;
  final DateTime? earnedAt;
  const AchievementPin(this.definition, this.progress, this.earnedAt);
  bool get earned => earnedAt != null;
  double get fraction => (progress / definition.target).clamp(0.0, 1.0).toDouble();
}

class AchievementBoard {
  final List<AchievementPin> pins;
  AchievementBoard._(List<AchievementPin> pins) : pins = List.unmodifiable(pins);
  int get earnedCount => pins.where((pin) => pin.earned).length;
  int get total => pins.length;

  factory AchievementBoard.fromWorkouts(Iterable<WorkoutResult> history) {
    // Defend against repeated sync records; count each workout only once.
    final unique = <String, WorkoutResult>{for (final w in history) w.id: w};
    final workouts = unique.values.toList()..sort((a, b) => a.started.compareTo(b.started));
    final values = {for (final m in PinMetric.values) m: 0};
    final dates = <String, DateTime>{};
    int? lastDay;
    int currentDays = 0;
    for (final w in workouts) {
      // An empty or zero-duration session is not training evidence.
      if (w.seconds <= 0 && w.attempts == 0 && w.reps <= 0) continue;
      final local = w.started.toLocal();
      // UTC date-only ordinal avoids 23/25-hour DST calendar days.
      final day = DateTime.utc(local.year, local.month, local.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
      if (day != lastDay) {
        currentDays = lastDay != null && day == lastDay + 1 ? currentDays + 1 : 1;
        lastDay = day;
        if (currentDays > values[PinMetric.trainingDays]!) values[PinMetric.trainingDays] = currentDays;
      }
      values[PinMetric.workouts] = values[PinMetric.workouts]! + 1;
      values[PinMetric.attempts] = values[PinMetric.attempts]! + w.attempts;
      values[PinMetric.made] = values[PinMetric.made]! + w.made;
      // Legacy aggregate records cannot prove shot order.
      final run = w.bestStreak ?? 0;
      if (run > values[PinMetric.consecutiveMakes]!) values[PinMetric.consecutiveMakes] = run;
      for (final pin in pinDefinitions) {
        if (values[pin.metric]! >= pin.target) dates.putIfAbsent(pin.id, () => local);
      }
    }
    return AchievementBoard._([for (final pin in pinDefinitions) AchievementPin(pin, values[pin.metric]!, dates[pin.id])]);
  }
}
