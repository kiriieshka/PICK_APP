import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../data/store.dart';
import '../domain/models.dart';
import 'achievements.dart';
import 'design.dart';
import 'training.dart';
import 'settings.dart';
import 'profile.dart';
import 'rewards.dart';
import 'workouts.dart';
import 'social.dart';
import 'online_play.dart';

class HomePage extends StatelessWidget {
  final AppStore store;
  const HomePage(this.store, {super.key});
  @override
  Widget build(BuildContext c) {
    final s = store;
    final a = s.stats;
    return PageScroll(children: [
      Row(children: [
        const PickText('PICK', style: TextStyle(fontSize: 29, fontWeight: FontWeight.w900, letterSpacing: 1.6)),
        const Spacer(),
        const Icon(Icons.local_fire_department_rounded, color: orange, size: 23),
        Text('${a.streak}', style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(width: 9),
        InkWell(onTap: () => open(c, RewardsPage(store: s)), child: Coin(s.data.coins)),
        IconButton(tooltip: tr(c, 'Notifications'), onPressed: () => open(c, NotificationsPage(s)), icon: const Icon(Icons.notifications_none)),
      ]),
      gap(16),
      PickText('WELCOME BACK', style: TextStyle(color: accentText(c), fontWeight: FontWeight.w800, fontSize: 13)),
      gap(4),
      const PickText('Ready to get better?', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, letterSpacing: -.5)),
      gap(16),
      HomeNewsCarousel(s),
      section('DAILY CHALLENGE'),
      tile(c, Icons.sports_basketball, 'Make 10 shots', 'Complete today’s shooting challenge', onTap: () => open(c, ChallengePage(s, 'daily', 'Make 10 shots', 10)), trailing: Text('${s.todayMade.clamp(0, 10)} / 10', style: TextStyle(color: accentText(c), fontWeight: FontWeight.bold))),
      if (s.data.draft != null) ...[
        section('CONTINUE TRAINING'),
        tile(c, Icons.play_circle_outline, s.data.draft!['drill']['title'], '${clock(s.data.draft!['seconds'])} ${tr(c, 'saved • paused')}', onTap: () => open(c, TrainingPage(s, Drill.fromJson(obj(s.data.draft!['drill'])), resume: true))),
      ],
      section('ACHIEVEMENTS'),
      AchievementsPreview(s),
      section('WEEKLY PROGRESS'),
      _WeeklyProgress(s),
      section('POPULAR EXERCISES'),
      tile(c, Icons.layers_outlined, 'Browse workouts', 'Search and sort by local training frequency', onTap: () => open(c, CatalogPage(s))),
      if (s.saveError != null) tile(c, Icons.error_outline, 'Local save error', s.saveError!, onTap: () => open(c, SyncPage(s))),
    ]);
  }
}

class _NewsSlide {
  final String label, title, description, action;
  final IconData icon;
  const _NewsSlide(this.label, this.title, this.description, this.action, this.icon);
}

/// Static release-news catalog for now. Actions open existing features, not mock pages.
const _news = [
  _NewsSlide('NEW IN PICK', 'BUILD YOUR\nPIN COLLECTION.', 'Earn pins for shots, training streaks and personal milestones.', 'VIEW ACHIEVEMENTS', Icons.military_tech_outlined),
  _NewsSlide('FEATURE UPDATE', 'CHALLENGE\nA FRIEND.', 'Send a battle invitation and compare your training results.', 'EXPLORE BATTLES', Icons.emoji_events_outlined),
  _NewsSlide('TRAINING LIBRARY', 'MAKE EVERY\nSHOT COUNT.', 'Explore the drill catalog and find your next workout.', 'EXPLORE ACTIVITIES', Icons.sports_basketball_outlined),
];

class HomeNewsCarousel extends StatefulWidget {
  final AppStore store;
  const HomeNewsCarousel(this.store, {super.key});
  @override State<HomeNewsCarousel> createState() => _HomeNewsCarouselState();
}

class _HomeNewsCarouselState extends State<HomeNewsCarousel> {
  final PageController _controller = PageController();
  int _page = 0;
  @override void dispose() { _controller.dispose(); super.dispose(); }
  void _open(BuildContext c, int i) {
    if (i == 0) { open(c, AchievementsPage(widget.store)); }
    else if (i == 1) { open(c, OnlinePlayPage(widget.store, teams: false)); }
    else { widget.store.setTab(1); c.go('/workouts'); }
  }
  void _go(int i) {
    if (_controller.hasClients) _controller.animateToPage(i, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
  }
  @override
  Widget build(BuildContext c) {
    final scale = MediaQuery.textScalerOf(c).scale(14) / 14;
    return Column(children: [
      SizedBox(height: (230 + (scale - 1).clamp(0, 3) * 180).toDouble(), child: PageView.builder(
        key: const PageStorageKey('home-news'), controller: _controller, itemCount: _news.length,
        onPageChanged: (i) => setState(() => _page = i),
        itemBuilder: (c, i) {
          final news = _news[i];
          return Material(borderRadius: BorderRadius.circular(19), clipBehavior: Clip.antiAlias, child: Ink(
            decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFED7900), Color(0xFFC63C00)])),
            child: InkWell(onTap: () => _open(c, i), child: Stack(children: [
              Positioned(right: -12, bottom: 4, child: Icon(news.icon, size: 126, color: Colors.white.withOpacity(.09))),
              Padding(padding: const EdgeInsets.all(19), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: PickText(news.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: .6))), Text('${i + 1}/${_news.length}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700))]),
                gap(8), Expanded(child: SingleChildScrollView(physics: const NeverScrollableScrollPhysics(), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  PickText(news.title, style: const TextStyle(color: Colors.white, fontSize: 26, height: 1.02, fontWeight: FontWeight.w900)), gap(8),
                  PickText(news.description, style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.2, fontWeight: FontWeight.w500)),
                ]))), gap(8), Row(children: [Expanded(child: PickText(news.action, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13))), const Icon(Icons.arrow_forward, size: 21, color: Colors.white)]),
              ])),
            ])),
          ));
        },
      )),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 0; i < _news.length; i++) Semantics(button: true, selected: _page == i, label: '${tr(c, 'News slide')} ${i + 1}', child: InkWell(borderRadius: BorderRadius.circular(24), onTap: () => _go(i), child: SizedBox(width: 44, height: 44, child: Center(child: AnimatedContainer(duration: const Duration(milliseconds: 180), width: _page == i ? 24 : 7, height: 7, decoration: BoxDecoration(color: _page == i ? orange : lineColor(c), borderRadius: BorderRadius.circular(8))))))) ]),
    ]);
  }
}

class _WeeklyProgress extends StatelessWidget {
  final AppStore store;
  const _WeeklyProgress(this.store);
  @override Widget build(BuildContext c) {
    final now = DateTime.now();
    final dates = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    final counts = [for (final date in dates) store.data.workouts.where((w) => dayKey(w.started.toLocal()) == dayKey(date)).fold<int>(0, (v, w) => v + w.made)];
    final max = counts.fold<int>(1, (a, b) => a > b ? a : b);
    return Panel(onTap: () => open(c, AnalyticsPage(store)), child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (var i = 0; i < dates.length; i++) Expanded(child: Column(children: [
        Text('${counts[i]}', style: const TextStyle(fontSize: 11)), gap(3),
        Container(width: 18, height: 5 + 60 * counts[i] / max, decoration: BoxDecoration(color: counts[i] > 0 ? orange : lineColor(c), borderRadius: BorderRadius.circular(5))), gap(5),
        Text(dayKey(dates[i]).substring(8), style: const TextStyle(fontSize: 11)),
      ])),
    ]));
  }
}
