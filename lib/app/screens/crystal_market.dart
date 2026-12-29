/// Pazar'ın Mağaza bölümü (Murat 29 Ara, DENEME): kristalle günün üç
/// kahramanının parça paketleri ve kahraman tecrübesi. Sunucu kapatınca
/// (EconomyRules.crystalShopOpen) sekme hiç görünmez.
library;

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart'
    show EconomyRules, ShelfRules, XpRules, levelForXp, xpForLevel;
import 'package:kam_engine/kam_engine.dart' show HeroDef;

import '../economy/market.dart';
import '../economy/shelves.dart';
import '../economy/wallet.dart';
import '../heroes/hero_catalog.dart';
import '../heroes/hero_progress.dart';
import '../heroes/hero_xp.dart';
import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'market_panel.dart';

class CrystalMarketView extends StatefulWidget {
  const CrystalMarketView({super.key});

  @override
  State<CrystalMarketView> createState() => _CrystalMarketViewState();
}

class _CrystalMarketViewState extends State<CrystalMarketView> {
  bool _busy = false;

  void _done(ShelfResult r, String ok) {
    if (!mounted) return;
    setState(() => _busy = false);
    final l = L.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        parchmentSnack(switch (r) {
          ShelfResult.ok => ok,
          ShelfResult.soldOut => l.marketSoldOut,
          ShelfResult.notEnough => l.marketNotEnough,
        }, warn: r != ShelfResult.ok),
      );
  }

  Future<void> _buyPack(HeroDef h) async {
    final l = L.of(context);
    final name = TradeItem.shard(h.id).hero?.name(l) ?? h.id;
    final n = ShelfRules.shopShardsOf(h);
    const price = EconomyRules.shopPackPrice;
    final ok = await confirmCrystals(
      context,
      price,
      tx('Parça paketi', 'Shard pack'),
      tx(
        '$price kristale $n parça: $name.',
        '$n shards for $price crystals: $name.',
      ),
    );
    if (!ok || _busy) return;
    setState(() => _busy = true);
    final opened = <String>{};
    final r = await Shelves.instance.buyShopPack(h, opened: opened);
    _done(
      r,
      heroUnlockNote(l, opened: opened, gained: [h.id]) ?? l.marketBought,
    );
  }

  Future<void> _buyXp(XpPack p) async {
    final l = L.of(context);
    final id = await showParchmentSheet<String>(
      context,
      title: tx('Hangi kahraman?', 'Which hero?'),
      builder: (_) => _XpPicker(p),
    );
    if (id == null || !mounted) return;
    final name = TradeItem.shard(id).hero?.name(l) ?? id;
    final from = HeroXp.instance.levelOf(id);
    final to = _levelAfter(id, p);
    final ok = await confirmCrystals(
      context,
      p.price,
      tx('Kahraman tecrübesi', 'Hero experience'),
      tx(
        '${p.price} kristale $name ${kamNum(p.xp)} tecrübe kazanır. '
            'Şimdiki seviye $from, yeni seviye $to.',
        '$name gains ${kamNum(p.xp)} experience for ${p.price} crystals. '
            'Level now $from, then $to.',
      ),
    );
    if (!ok || _busy) return;
    setState(() => _busy = true);
    final r = await Shelves.instance.buyXp(p, id);
    _done(
      r,
      tx(
        '$name tecrübe kazandı. Seviye: ${HeroXp.instance.levelOf(id)}.',
        '$name gained experience. Level: ${HeroXp.instance.levelOf(id)}.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      Shelves.instance,
      Wallet.instance,
      HeroProgress.listenable,
    ]),
    builder: (context, _) {
      final l = L.of(context);
      final left = Shelves.untilRefresh();
      final anyone = _xpHeroes().isNotEmpty;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
            children: [
              SectionTitle(tx('Günün kahramanları', 'Heroes of the day')),
              Text(
                l.marketRefreshIn(left.inHours, left.inMinutes % 60),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: KamColors.bone,
                  shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                ),
              ),
              const SizedBox(height: 10),
              for (final h in Shelves.instance.shopHeroes)
                _Card(
                  icon: TradeItemIcon(TradeItem.shard(h.id), size: 50),
                  title: TradeItem.shard(h.id).hero?.name(l) ?? h.id,
                  text: Shelves.instance.shopSold(h)
                      ? l.marketSoldOut
                      : tx(
                          '${ShelfRules.shopShardsOf(h)} parça, günde 1',
                          '${ShelfRules.shopShardsOf(h)} shards, once a day',
                        ),
                  price: EconomyRules.shopPackPrice,
                  sold: Shelves.instance.shopSold(h),
                  onTap: _busy ? null : () => _buyPack(h),
                ),
              const SizedBox(height: 8),
              SectionTitle(tx('Kahraman tecrübesi', 'Hero experience')),
              for (final p in XpPack.values)
                _Card(
                  icon: const SlotIcon(
                    UiAsset.iconHeroes,
                    Icons.auto_awesome,
                    size: 46,
                  ),
                  title: tx(
                    '${kamNum(p.xp)} tecrübe',
                    '${kamNum(p.xp)} experience',
                  ),
                  text: anyone
                      ? tx('Seçtiğin kahramana', 'For a hero you pick')
                      : tx(
                          'Bütün kahramanların son seviyede',
                          'All your heroes are at max level',
                        ),
                  price: p.price,
                  sold: !anyone,
                  onTap: _busy ? null : () => _buyXp(p),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Tecrübe alabilen kahramanlar: sahip olunan, son seviyede olmayan.
Iterable<HeroEntry> _xpHeroes() => heroCatalog.where(
  (h) =>
      HeroProgress.owns(h.id) &&
      HeroXp.instance.levelOf(h.id) < XpRules.maxLevel,
);

int _levelAfter(String id, XpPack p) {
  final xp = HeroXp.instance.xpOf(id) + p.xp;
  final cap = xpForLevel(XpRules.maxLevel);
  return levelForXp(xp > cap ? cap : xp);
}

class _Card extends StatelessWidget {
  const _Card({
    required this.icon,
    required this.title,
    required this.text,
    required this.price,
    required this.sold,
    required this.onTap,
  });

  final Widget icon;
  final String title;
  final String text;
  final int price;
  final bool sold;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: ShelfFrame(
      child: Row(
        children: [
          icon,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: KamColors.bone,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 11,
                    color: sold ? KamColors.kilimRed : KamColors.boneDim,
                  ),
                ),
              ],
            ),
          ),
          if (!sold) ...[
            const SizedBox(width: 6),
            CrystalButton(price: price, onTap: onTap),
          ],
        ],
      ),
    ),
  );
}

/// Tecrübenin gideceği kahraman: şimdiki ve alınca çıkacağı seviye.
class _XpPicker extends StatelessWidget {
  const _XpPicker(this.pack);

  final XpPack pack;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    const bold = TextStyle(fontWeight: FontWeight.w700, fontSize: 13);
    return SingleChildScrollView(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 10,
        children: [
          for (final h in _xpHeroes())
            Semantics(
              button: true,
              label: h.name(l),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).pop(h.id),
                child: SizedBox(
                  width: 84,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TradeItemIcon(TradeItem.shard(h.id), size: 52),
                      const SizedBox(height: 3),
                      Text(
                        h.name(l),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('${HeroXp.instance.levelOf(h.id)}', style: bold),
                          const Icon(
                            Icons.arrow_right_alt,
                            size: 18,
                            color: KamColors.ink,
                          ),
                          Text('${_levelAfter(h.id, pack)}', style: bold),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
