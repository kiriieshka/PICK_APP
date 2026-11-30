import 'package:flutter/material.dart';
import '../data/store.dart';
import '../domain/achievements.dart';
import '../domain/models.dart';
import 'design.dart';

IconData pinIcon(PinMetric metric) => switch (metric) {
  PinMetric.workouts => Icons.military_tech_outlined,
  PinMetric.attempts => Icons.sports_basketball_outlined,
  PinMetric.made => Icons.gps_fixed_rounded,
  PinMetric.trainingDays => Icons.local_fire_department_rounded,
  PinMetric.consecutiveMakes => Icons.bolt_rounded,
};

/// Enamel-style pins, with earned and locked states that do not rely on color alone.
class PinEmblem extends StatelessWidget {
  final AchievementPin pin;
  final double size;
  const PinEmblem(this.pin, {super.key, this.size = 72});
  @override
  Widget build(BuildContext context) {
    final earned = pin.earned;
    final target = pin.definition.target;
    final edge = earned ? const Color(0xFFFFB96B) : lineColor(context);
    return SizedBox(width: size, height: size, child: Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: earned ? const [Color(0xFFFFAC44), Color(0xFFB93C00)] : [panelColor(context), lineColor(context)]),
        border: Border.all(color: edge, width: 2),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(darkMode(context) ? .35 : .16), blurRadius: 4, offset: const Offset(0, 3))],
      ), child: Padding(padding: EdgeInsets.all(size * .09), child: DecoratedBox(decoration: BoxDecoration(
        shape: BoxShape.circle, border: Border.all(color: edge.withOpacity(.7)),
      ), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(pinIcon(pin.definition.metric), size: size * .35, color: earned ? Colors.white : muted(context)),
        Text('$target', textScaler: TextScaler.noScaling, style: TextStyle(fontSize: size * .17, fontWeight: FontWeight.w900, color: earned ? Colors.white : muted(context), height: 1)),
      ]))))),
      Positioned(right: -1, bottom: -1, child: Container(
        width: size * .29, height: size * .29,
        decoration: BoxDecoration(color: earned ? const Color(0xFFFFD18A) : panelColor(context), shape: BoxShape.circle, border: Border.all(color: edge)),
        child: Icon(earned ? Icons.check_rounded : Icons.lock_outline, size: size * .16, color: earned ? const Color(0xFF743000) : muted(context)),
      )),
    ]));
  }
}

class AchievementsPreview extends StatelessWidget {
  final AppStore store;
  const AchievementsPreview(this.store, {super.key});
  @override
  Widget build(BuildContext context) {
    final board = AchievementBoard.fromWorkouts(store.data.workouts);
    final display = <AchievementPin>[
      ...board.pins.where((p) => p.earned),
      ...board.pins.where((p) => !p.earned),
    ].take(3);
    return Panel(onTap: () => open(context, AchievementsPage(store)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const PickText('Pin collection', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        gap(4), subtitle(context, '${board.earnedCount} / ${board.total} ${tr(context, 'pins earned')}'),
      ])), const Icon(Icons.chevron_right)]),
      gap(16),
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (final pin in display) PinEmblem(pin, size: 62)]),
      gap(16), ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: board.earnedCount / board.total, minHeight: 5, color: orange, backgroundColor: lineColor(context))),
      gap(10), PickText('View all achievements', style: TextStyle(color: accentText(context), fontWeight: FontWeight.w800)),
    ]));
  }
}

class AchievementsPage extends StatelessWidget {
  final AppStore store;
  const AchievementsPage(this.store, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (c, _) {
    if (store.active == null) return const SizedBox.shrink();
    final board = AchievementBoard.fromWorkouts(store.data.workouts);
    return PickPage('Achievements', [
      heading('Your pin board'), gap(6), subtitle(c, 'Train and unlock milestones. Tap any pin for details.'), gap(16),
      Panel(child: Row(children: [const OrangeIcon(Icons.military_tech), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        PickText('${board.earnedCount} / ${board.total}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        subtitle(c, 'pins earned'), gap(7), LinearProgressIndicator(value: board.earnedCount / board.total, color: orange, backgroundColor: lineColor(c)),
      ]))])), gap(16),
      Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: darkMode(c) ? const Color(0xFF1C1C1C) : const Color(0xFFE7E2DA), borderRadius: BorderRadius.circular(22), border: Border.all(color: lineColor(c))), child: LayoutBuilder(builder: (c, constraints) {
        final scale = MediaQuery.textScalerOf(c).scale(12) / 12;
        final columns = (constraints.maxWidth / (112 * scale.clamp(1.0, 1.6))).floor().clamp(1, 4).toInt();
        return GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: board.total,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, crossAxisSpacing: 8, mainAxisSpacing: 10, mainAxisExtent: 102 + 70 * scale),
          itemBuilder: (c, i) {
            final pin = board.pins[i];
            return Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(12), onTap: () => _details(c, pin), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 7), child: Column(children: [
              PinEmblem(pin, size: 66), gap(8), Expanded(child: Center(child: PickText(pin.definition.title, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)))),
              PickText(pin.earned ? 'Earned' : '${pin.progress.clamp(0, pin.definition.target)} / ${pin.definition.target}', style: TextStyle(fontSize: 11, color: pin.earned ? accentText(c) : muted(c)), maxLines: 1, overflow: TextOverflow.ellipsis),
              gap(6), ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: pin.fraction, minHeight: 3, color: pin.earned ? orange : muted(c), backgroundColor: lineColor(c))),
            ]))));
          });
      })), gap(12), subtitle(c, 'Personal milestones use saved training history, including manual results. Corrections and deletions update the board.'),
    ]);
  });
  void _details(BuildContext context, AchievementPin pin) {
    showModalBottomSheet<void>(context: context, showDragHandle: true, isScrollControlled: true, builder: (c) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 4, 24, 24), child: Column(mainAxisSize: MainAxisSize.min, children: [
      PinEmblem(pin, size: 100), gap(18), PickText(pin.definition.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900)), gap(8), PickText(pin.definition.description, textAlign: TextAlign.center), gap(18),
      LinearProgressIndicator(value: pin.fraction, minHeight: 7, color: orange, backgroundColor: lineColor(c)), gap(8),
      Text('${pin.progress.clamp(0, pin.definition.target)} / ${pin.definition.target}', style: const TextStyle(fontWeight: FontWeight.w800)), gap(12),
      if (pin.earned) PickText('${tr(c, 'Earned on')} ${dayKey(pin.earnedAt!)}') else const PickText('Keep training to unlock this pin.'), gap(20),
      SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(c), child: const PickText('Close'))),
    ]))));
  }
}
