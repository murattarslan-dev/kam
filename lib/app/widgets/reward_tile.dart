/// Kazanılan öğe karoları: simge, +adet, ad. Sandık açılışı ve bölüm
/// ganimeti kullanır.
library;

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart' show Loot;
import 'package:kam_engine/kam_engine.dart';

import '../economy/market.dart';
import '../heroes/hero_catalog.dart';
import '../l10n/gen/app_localizations.dart';
import '../screens/market_panel.dart';
import '../theme.dart';
import 'kam_widgets.dart';

/// Ganimetin öğeleri, gösterim sırasıyla: akçe, cevherler, parçalar.
List<(TradeItem, int)> lootItems(Loot loot) => [
  if (loot.akce > 0) (const TradeItem.akce(), loot.akce),
  for (final e in HeroElement.values)
    if ((loot.ore[e] ?? 0) > 0) (TradeItem.ore(e), loot.ore[e]!),
  for (final h in heroCatalog)
    if ((loot.shards[h.id] ?? 0) > 0)
      (TradeItem.shard(h.id), loot.shards[h.id]!),
];

class RewardTile extends StatelessWidget {
  const RewardTile({super.key, required this.item, required this.amount});

  final TradeItem item;
  final int amount;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return SizedBox(
      width: 82,
      child: KamFrame(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        semanticLabel: '${tradeItemName(l, item)} $amount',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TradeItemIcon(item, size: 38),
            const SizedBox(height: 2),
            Text(
              '+${kamNum(amount)}',
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: KamColors.bone,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                switch (item.kind) {
                  TradeKind.shard => item.hero?.name(l) ?? '',
                  TradeKind.ore => elementLabel(l, item.element!),
                  _ => tradeItemName(l, item),
                },
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontSize: 10,
                  color: KamColors.boneDim,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
