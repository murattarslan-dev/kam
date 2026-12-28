/// Envanter sekmesi (Murat 19 Ara): kahraman parçaları, altı cevher,
/// Töz'ler ve sandıklar. Töz üretimi ve sandıklar henüz yok.
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../economy/chests.dart';
import '../economy/economy_rules.dart';
import '../economy/wallet.dart';
import '../economy/toz_gear.dart';
import '../heroes/hero_catalog.dart';
import '../heroes/hero_detail_screen.dart';
import '../heroes/hero_progress.dart';
import '../heroes/hero_shards.dart';
import '../heroes/heroes_screen.dart' show VeiledHeroCard;
import '../heroes/toz_slots.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import 'chest_open.dart';
import '../l10n/tx.dart';
import '../research/research_screen.dart';
import 'market_panel.dart' show chestAsset, chestName;
import '../../sandbox/battle_hud.dart';
import '../analytics/play_log.dart';

/// Cevher ikonunun yolu (`assets/ui/icon_ore_<element>.webp`); yoksa null.
String? oreIconPath(HeroElement e) {
  final p = 'assets/ui/icon_ore_${e.name}.webp';
  return UiAssets.instance.hasPath(p) ? p : null;
}

class InventoryPanel extends StatelessWidget {
  const InventoryPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: HeroProgress.listenable,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final l = L.of(context);
    final shards = HeroShards.instance;
    // Açılmaya / sıradaki yıldıza en yakın olanlar üstte.
    final rows = <(HeroEntry, int, int, int)>[];
    for (final h in heroCatalog) {
      final have = shards.shardsOf(h.id);
      final owned = HeroProgress.owns(h.id);
      final stars = shards.starsOf(h.id);
      if (have == 0) continue;
      final need = !owned
          ? EconomyRules.unlockShards
          : stars >= EconomyRules.maxStars
          ? have
          : EconomyRules.starShardCost(stars + 1);
      rows.add((h, have, need, stars));
    }
    rows.sort((a, b) => (b.$2 / b.$3).compareTo(a.$2 / a.$3));
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          children: [
            SectionTitle(l.invShards),
            if (rows.isEmpty)
              _empty(l.invShardsEmpty)
            else
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (h, have, _, _) in rows)
                      _ShardTile(hero: h, count: have),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            SectionTitle(l.invOres),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in HeroElement.values) _OreTile(element: e),
              ],
            ),
            const SizedBox(height: 14),
            SectionTitle(l.invToz),
            // Tarifler Hayat Ağacı'nda açılır; ağaç hikaye bitince gelir
            // (Murat 20 Ara).
            if (!TozForge.instance.treeOpen)
              _empty(
                tx(
                  'Töz tarifleri hikaye bitince Hayat Ağacı\'nda açılır.',
                  'Töz recipes unlock in the Tree of Life once the story ends.',
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Center(
                  child: KamButton(
                    label: kamUpper(context, tx('Hayat Ağacı', 'Tree of Life')),
                    kind: KamButtonKind.secondary,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        settings: const Seen('hayat_agaci'),
                        builder: (_) => const ResearchScreen(),
                      ),
                    ),
                  ),
                ),
              ),
            for (final r in gearRecipes)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: GearRecipeTile(recipe: r),
              ),
            const SizedBox(height: 14),
            SectionTitle(l.invChests),
            const _ChestRow(),
          ],
        ),
      ),
    );
  }

  static Widget _empty(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 13,
        fontStyle: FontStyle.italic,
        color: KamColors.boneDim,
      ),
    ),
  );
}

/// Kahraman parçası: Kahramanlar ekranındaki kartın küçüğü (takım
/// çerçevesi, takım arka planı, sahip olunan kademenin portresi), altında
/// elde duran parça. Açılmamış kahraman soluk, 1. kademe portresiyle.
class _ShardTile extends StatelessWidget {
  const _ShardTile({required this.hero, required this.count});

  final HeroEntry hero;
  final int count;

  static const _width = 74.0;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final owned = HeroProgress.owns(hero.id);
    final art = hero.art(owned ? HeroProgress.ownedTier(hero.id) : 1);
    final known = HeroProgress.revealed(hero.id);
    return Semantics(
      button: true,
      label: known
          ? '${hero.name(l)}, $count'
          : '${tx('Gizli kahraman', 'Hidden hero')}, $count',
      child: GestureDetector(
        onTap: !known
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const Seen('kahraman'),
                  builder: (_) => HeroDetailScreen(heroes: [hero]),
                ),
              ),
        child: SizedBox(
          width: _width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: _width,
                height: _width * HeroFrameCard.ratio,
                child: Opacity(
                  opacity: owned || !known ? 1 : 0.45,
                  child: !known
                      ? VeiledHeroCard(hero: hero, compact: true)
                      : HeroFrameCard.available
                      ? HeroFrameCard(
                          team: hero.team,
                          element: hero.element,
                          role: hero.role,
                          name: hero.name(l),
                          art: art,
                          focus: art == hero.art(1) ? hero.cardFocus : null,
                          compact: true,
                          placeholder: Icon(
                            Icons.pets,
                            color: teamTint(hero.team),
                          ),
                        )
                      : KamFrame(
                          padding: const EdgeInsets.all(4),
                          child: art == null
                              ? const SizedBox.expand()
                              : FocusedArt(art, focus: hero.cardFocus),
                        ),
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (UiAssets.instance.has(UiAsset.iconShard))
                    const Padding(
                      padding: EdgeInsets.only(right: 3),
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: AssetOr(
                          UiAsset.iconShard,
                          fit: BoxFit.contain,
                          fallback: SizedBox.shrink(),
                        ),
                      ),
                    ),
                  Text(
                    kamNum(count),
                    style: TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: owned ? KamColors.bone : KamColors.boneDim,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OreTile extends StatelessWidget {
  const _OreTile({required this.element});

  final HeroElement element;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final path = oreIconPath(element) ?? elementIconPath(element);
    final name = l.oreOf(elementLabel(l, element));
    return Semantics(
      label: name,
      child: SizedBox(
        width: 84,
        child: KamFrame(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 34,
                height: 34,
                child: path == null
                    ? Icon(
                        elementIcon(element),
                        color: elementTint(element),
                        size: 28,
                      )
                    : Image.asset(path, fit: BoxFit.contain),
              ),
              const SizedBox(height: 2),
              Text(
                kamNum(Wallet.instance.oreOf(element)),
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: KamColors.bone,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  elementLabel(l, element),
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
      ),
    );
  }
}

/// Sandıklar: her tür bir kutu, sayısı ve Aç düğmesi; olmayan soluk.
class _ChestRow extends StatelessWidget {
  const _ChestRow();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Chests.instance,
    builder: (context, _) {
      final l = L.of(context);
      return Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [for (final k in ChestKind.values) _ChestTile(kind: k)],
          ),
          if (Chests.instance.total == 0) _emptyNote(l.invChestsEmpty),
        ],
      );
    },
  );

  static Widget _emptyNote(String t) => InventoryPanel._empty(t);
}

class _ChestTile extends StatelessWidget {
  const _ChestTile({required this.kind});

  final ChestKind kind;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final n = Chests.instance.countOf(kind);
    return SizedBox(
      width: 100,
      child: KamFrame(
        enabled: n > 0,
        onTap: n > 0 ? () => openChestFlow(context, kind) : null,
        semanticLabel: '${chestName(l, kind)} $n',
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Opacity(
          opacity: n > 0 ? 1 : 0.45,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SlotIcon(chestAsset(kind), Icons.inventory_2, size: 54),
              const SizedBox(height: 2),
              Text(
                '×${kamNum(n)}',
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: KamColors.bone,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  n > 0 ? kamUpper(context, l.chestOpen) : chestName(l, kind),
                  style: TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    color: n > 0 ? KamColors.gold : KamColors.boneDim,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
