/// Envanter sekmesi (Murat 19 Ara): kahraman parçaları, altı cevher,
/// Töz'ler ve sandıklar. Töz üretimi ve sandıklar henüz yok.
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../economy/economy_rules.dart';
import '../economy/wallet.dart';
import '../heroes/hero_catalog.dart';
import '../heroes/hero_detail_screen.dart';
import '../heroes/hero_progress.dart';
import '../heroes/hero_shards.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';

/// Cevher ikonunun yolu (`assets/ui/icon_ore_<element>.png`); yoksa null.
String? oreIconPath(HeroElement e) {
  final p = 'assets/ui/icon_ore_${e.name}.png';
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
              for (final (h, have, need, stars) in rows)
                _ShardRow(
                  hero: h,
                  label: HeroProgress.owns(h.id)
                      ? l.invStarProgress(stars, have, need)
                      : l.invUnlockProgress(have, need),
                  value: need == 0 ? 1 : have / need,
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
            const _Faded([
              UiAsset.tozSocketLocked,
              UiAsset.tozSocketLocked,
              UiAsset.tozSocketLocked,
            ]),
            _empty(l.invTozEmpty),
            const SizedBox(height: 14),
            SectionTitle(l.invChests),
            const _Faded([
              UiAsset.chestDaily,
              UiAsset.chestValuable,
              UiAsset.chestEvent,
            ]),
            _empty(l.invChestsEmpty),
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

/// Henüz olmayan bölümde soluk örnek görseller (Töz yuvaları, sandıklar).
class _Faded extends StatelessWidget {
  const _Faded(this.assets);

  final List<UiAsset> assets;

  @override
  Widget build(BuildContext context) {
    if (!assets.every(UiAssets.instance.has)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Opacity(
        opacity: 0.4,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final a in assets)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: SlotIcon(a, Icons.lock, size: 54),
              ),
          ],
        ),
      ),
    );
  }
}

class _ShardRow extends StatelessWidget {
  const _ShardRow({
    required this.hero,
    required this.label,
    required this.value,
  });

  final HeroEntry hero;
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final owned = HeroProgress.owns(hero.id);
    final art = hero.art(owned ? HeroProgress.ownedTier(hero.id) : 1);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: KamFrame(
        semanticLabel: hero.name(l),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HeroDetailScreen(heroes: [hero], initial: 0),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            // Kahraman parça çerçevesinin içinde (kırık tılsım).
            SizedBox(
              width: 46,
              height: 46,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Opacity(
                      opacity: owned ? 1 : 0.45,
                      child: art == null
                          ? Icon(Icons.pets, color: teamTint(hero.team))
                          : Image.asset(art, fit: BoxFit.contain),
                    ),
                  ),
                  if (UiAssets.instance.has(UiAsset.shardFrame))
                    const AssetOr(
                      UiAsset.shardFrame,
                      fit: BoxFit.contain,
                      fallback: SizedBox.shrink(),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          kamUpper(context, hero.name(l)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: KamFonts.title,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: KamColors.gold,
                          ),
                        ),
                      ),
                      Text(
                        label,
                        style: const TextStyle(
                          fontFamily: KamFonts.title,
                          fontSize: 12,
                          color: KamColors.bone,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  KamMeter(value: value, color: KamColors.ember, height: 6),
                ],
              ),
            ),
          ],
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
