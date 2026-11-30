import 'package:flutter/material.dart';
import '../data/store.dart';
import '../domain/models.dart';
import 'design.dart';
class Collection {
  final String id, title, caption; final int count, price; final IconData icon;
  const Collection(this.id, this.title, this.caption, this.count, this.price, this.icon);
}
const collections = [Collection('cards','PICK\nPlayer Cards','DIGITAL COLLECTIBLES',50,50,Icons.style_outlined), Collection('jerseys','Jersey\nCollection','DIGITAL JERSEYS',23,100,Icons.checkroom_outlined), Collection('kicks','Court\nKicks','DIGITAL SNEAKERS',15,150,Icons.directions_run)];
class RewardsPage extends StatelessWidget {
  final AppStore store;
  const RewardsPage({super.key, required this.store});
  @override Widget build(BuildContext context) => PickPage('Rewards', [Row(children: [Expanded(child: heading('Rewards')), Coin(store.data.coins)]), const SizedBox(height: 20), if(store.data.workouts.isNotEmpty) tile(context, Icons.military_tech, 'First workout', 'Earned on ${dayKey(store.data.workouts.last.started)}'), if(store.data.workouts.fold<int>(0,(a,w)=>a+w.made)>=100) tile(context, Icons.emoji_events, 'Century shooter', '100 made shots'), for (final collection in collections) Padding(padding: const EdgeInsets.only(bottom: 13), child: RewardTile(collection: collection, store: store)), const SizedBox(height: 5), Center(child: subtitle(context, 'Train, earn coins and build your collection.'))]);
}
class RewardTile extends StatelessWidget {
  final Collection collection; final AppStore store;
  const RewardTile({super.key, required this.collection, required this.store});
  @override Widget build(BuildContext context) {
    final c = collection; final theme = darkMode(context) ? 'dark' : 'light';
    return Panel(
      padding: EdgeInsets.zero,
      onTap: () => open(context, CollectionPage(store: store, collection: c)),
      child: SizedBox(height: 155, child: Stack(children: [
        Positioned.fill(child: Align(alignment: Alignment.centerRight,
          child: FractionallySizedBox(widthFactor: .55, heightFactor: 1,
            child: ShaderMask(
              shaderCallback: (r) => const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Colors.transparent, Colors.white, Colors.white], stops: [0,.2,1]).createShader(r),
              blendMode: BlendMode.dstIn,
              child: Image.asset('assets/rewards/${c.id}_$theme.webp', fit: BoxFit.cover, alignment: Alignment.centerRight,
                errorBuilder: (_, __, ___) => Center(child: Icon(c.icon, color: orange, size: 85))),
            ),
          ),
        )),
        Positioned(left: 15, top: 0, bottom: 0, right: 0,
          child: Align(alignment: Alignment.centerLeft,
            child: FractionallySizedBox(widthFactor: .52,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                PickText(c.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.03, letterSpacing: -.4)),
                const SizedBox(height: 7),
                PickText(c.caption, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: muted(context))),
                const SizedBox(height: 12),
                PickText('${store.data.unlocked.where((id)=>id.startsWith("${c.id}-")).length} / ${c.count}', style: TextStyle(fontSize: 19, color: accentText(context), fontWeight: FontWeight.w900)),
              ]),
            ),
          ),
        ),
      ])),
    );
  }
}
class CollectionPage extends StatelessWidget {
  final AppStore store; final Collection collection;
  const CollectionPage({super.key, required this.store, required this.collection});
  @override Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) => Scaffold(appBar: AppBar(title: PickText(collection.title.replaceAll('\n',' ')), actions: [Padding(padding: const EdgeInsets.only(right: 15), child: Coin(store.data.coins))]), body: SafeArea(child: PageScroll(children: [heading(collection.title.replaceAll('\n',' ')), const SizedBox(height: 5), subtitle(context, '${store.data.unlocked.where((id)=>id.startsWith("${collection.id}-")).length} of ${collection.count} unlocked • ${collection.price} coins each'), const SizedBox(height: 18), GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: collection.count, gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, mainAxisExtent: 150), itemBuilder: (context,i) { final id = '${collection.id}-${i+1}'; final owned = store.data.unlocked.contains(id); return Panel(onTap: () => detail(context, id, i+1), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(owned ? collection.icon : Icons.lock_outline, color: owned ? orange : muted(context), size: 42), const SizedBox(height: 7), PickText('No. ${(i+1).toString().padLeft(2,'0')}', style: const TextStyle(fontWeight: FontWeight.w800)), const SizedBox(height: 5), if (owned) const PickText('Unlocked', style: TextStyle(fontSize: 12)) else Coin(collection.price)])); })]))));
  void detail(BuildContext context, String id, int number) {
    showDialog<void>(context: context, builder: (c) => ListenableBuilder(listenable: store, builder: (c, _) { final owned = store.data.unlocked.contains(id); final canBuy = store.data.coins >= collection.price; return AlertDialog(title: PickText('Collectible #$number'), content: Column(mainAxisSize: MainAxisSize.min, children: [Icon(collection.icon, size: 80, color: orange), const SizedBox(height: 12), PickText(owned ? 'Already in your collection.' : canBuy ? 'Unlock for ${collection.price} coins?' : 'You need ${collection.price - store.data.coins} more coins.'), const SizedBox(height: 8), Coin(store.data.coins)]), actions: [TextButton(onPressed: () => Navigator.pop(c), child: PickText(owned ? 'Close' : 'Cancel')), if (!owned) FilledButton(onPressed: !canBuy ? null : () { if (store.redeem(id, collection.price)) Navigator.pop(c); }, child: const PickText('Unlock'))]); }));
  }
}
