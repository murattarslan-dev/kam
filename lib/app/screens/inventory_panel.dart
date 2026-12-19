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

/// Kahraman parçası: kırık tılsım çerçevesinde kahramanın portresi (1.
/// kademe görselinde başa yakınlaşır), altında elde duran parça. Açılmamış
/// kahraman soluk (Murat 19 Ara: yalnız ikon ve sayı).
class _ShardTile extends StatelessWidget {
  const _ShardTile({required this.hero, required this.count});

  final HeroEntry hero;
  final int count;

  static const _size = 76.0;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final owned = HeroProgress.owns(hero.id);
    return Semantics(
      button: true,
      label: '${hero.name(l)}, $count',
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HeroDetailScreen(heroes: [hero]),
          ),
        ),
        child: SizedBox(
          width: _size,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: _size,
                height: _size,
                child: Stack(
                  children: [
                    // Çerçevenin iç oyuğu (512 px görselde x 157-355,
                    // y 116-395); portre kenar altına biraz taşar.
                    Positioned(
                      left: _size * 0.28,
                      right: _size * 0.28,
                      top: _size * 0.2,
                      bottom: _size * 0.2,
                      child: Opacity(
                        opacity: owned ? 1 : 0.4,
                        child: HeroPortrait(hero: hero),
                      ),
                    ),
                    if (UiAssets.instance.has(UiAsset.shardFrame))
                      const Positioned.fill(
                        child: AssetOr(
                          UiAsset.shardFrame,
                          fit: BoxFit.contain,
                          fallback: SizedBox.shrink(),
                        ),
                      ),
                  ],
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
        ),
      ),
    );
  }
}

/// Kahramanın baş portresi: 1. kademe görselinde [HeroEntry.cardFocus]
/// noktası kutunun ortasına gelir. Odak yoksa görselin tamamı.
class HeroPortrait extends StatelessWidget {
  const HeroPortrait({super.key, required this.hero, this.zoom = 1.2});

  final HeroEntry hero;

  /// Kart yakınlaşmasına göre ek çarpan (kart portreden daha geniş gösterir).
  final double zoom;

  @override
  Widget build(BuildContext context) {
    final art = hero.art(1);
    if (art == null) {
      return Icon(Icons.pets, color: teamTint(hero.team));
    }
    final f = hero.cardFocus;
    if (f == null) return Image.asset(art, fit: BoxFit.cover, cacheWidth: 300);
    return LayoutBuilder(
      builder: (context, box) {
        final ih = box.maxHeight * f.height * zoom * (f.aspect > 1 ? 1.6 : 1);
        final iw = ih * f.aspect;
        return ClipRect(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: box.maxWidth * 0.5 - iw * f.x,
                top: box.maxHeight * 0.5 - ih * f.y,
                width: iw,
                height: ih,
                child: Image.asset(art, cacheWidth: 400),
              ),
            ],
          ),
        );
      },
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
