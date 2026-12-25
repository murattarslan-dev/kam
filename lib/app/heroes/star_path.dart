/// Kahraman detayındaki yıldız yolu (Murat 19 Ara): açılmamış kahramanda
/// 10 parçalık açılış çubuğu ve hikaye şartı; açık kahramanda 3 sıra × 5 yıldız (2. kademe
/// yolu bronz, 3. kademe yolu altın, 3. kademeden sonrası ak ışık), sonraki
/// yıldızın parça çubuğu, bedeli ve "Yıldız doldur" düğmesi.
library;

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart' show joinChapterOf, readySideStoryOf;
import 'package:kam_engine/kam_engine.dart';

import '../economy/economy_rules.dart';
import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';
import '../story/story_map_data.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'hero_catalog.dart';
import 'hero_progress.dart';
import 'hero_shards.dart';
import 'hero_xp.dart';
import 'kam_level.dart';

class StarPath extends StatelessWidget {
  const StarPath({super.key, required this.heroId});

  final String heroId;

  static const _small = TextStyle(
    fontFamily: KamFonts.title,
    fontSize: 12,
    color: KamColors.bone,
  );

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final shards = HeroShards.instance;
    final have = shards.shardsOf(heroId);
    if (!HeroProgress.owns(heroId)) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _shardLine(
            l.heroShardsUnlock(have, EconomyRules.unlockShards),
            have / EconomyRules.unlockShards,
          ),
          const SizedBox(height: 6),
          _StoryCond(heroId: heroId, tier: 1),
          const SizedBox(height: 8),
          _ReadyButton(
            label: tx('Kahramanı aç', 'Unlock hero'),
            ready: HeroProgress.canOpen(heroId),
            action: () => shards.open(heroId),
            done: l.marketHeroOpened(
              heroCatalog.firstWhere((h) => h.id == heroId).name(l),
            ),
          ),
        ],
      );
    }
    final stars = shards.starsOf(heroId);
    final owned = HeroProgress.ownedTier(heroId);
    final next = stars + 1;
    final block = shards.blockFor(heroId);
    final bonusPct = (Rules.starStatBonus * 100 * stars).round();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < 3; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 34,
                  child: Text(
                    ['I›II', 'II›III', 'III+'][row],
                    style: _small.copyWith(
                      fontSize: 10,
                      color: KamColors.boneDim,
                    ),
                  ),
                ),
                for (var i = 0; i < Rules.starsPerTier; i++)
                  _Star(filled: row * Rules.starsPerTier + i < stars, row: row),
              ],
            ),
          ),
        Text(l.heroStarBonus(bonusPct), style: _small),
        const SizedBox(height: 6),
        if (block == StarBlock.maxed)
          Text(l.heroStarMaxed, style: _small.copyWith(color: KamColors.gold))
        else if (block == StarBlock.tierLocked)
          _TierUp(heroId: heroId, tier: EconomyRules.tierNeededForStar(next))
        else ...[
          _shardLine(
            l.heroStarCost(
              EconomyRules.starShardCost(next),
              kamNum(EconomyRules.starAkceCost(next)),
            ),
            have / EconomyRules.starShardCost(next),
          ),
          const SizedBox(height: 2),
          Text(l.heroShardsHave(have), style: _small.copyWith(fontSize: 11)),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: KamFrame(
              enabled: block == null,
              semanticLabel: l.heroFillStar,
              onTap: () => _fill(context, block, next, owned),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              child: Text(
                kamUpper(context, l.heroFillStar),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  letterSpacing: 1.5,
                  color: block == null ? KamColors.gold : KamColors.boneDim,
                  shadows: const [Shadow(color: Colors.black, blurRadius: 4)],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _fill(
    BuildContext context,
    StarBlock? block,
    int next,
    int owned,
  ) async {
    final l = L.of(context);
    final messenger = ScaffoldMessenger.of(context);
    void say(String t, {bool warn = false}) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(parchmentSnack(t, warn: warn));
    switch (block) {
      case StarBlock.shards:
        say(l.heroStarNoShards, warn: true);
        return;
      case StarBlock.akce:
        say(l.heroStarNoAkce, warn: true);
        return;
      case StarBlock.maxed:
      case StarBlock.tierLocked:
        return;
      case null:
        if (await HeroShards.instance.fillStar(heroId)) {
          say(l.heroStarFilled(next));
        }
    }
  }

  Widget _shardLine(String text, double value) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 260),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SlotIcon(UiAsset.iconShard, Icons.diamond_outlined, size: 18),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(text, style: _small),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        KamMeter(value: value, color: KamColors.ember, height: 6),
      ],
    ),
  );
}

/// Kademe yolunun yıldızları dolunca: koşul listesi (yıldız, kahraman
/// seviyesi, kam seviyesi) ve hepsi tamamsa "Kademe atlat" düğmesi.
class _TierUp extends StatelessWidget {
  const _TierUp({required this.heroId, required this.tier});

  final String heroId;
  final int tier;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final stars = HeroProgress.stars(heroId);
    final level = HeroProgress.level(heroId);
    final kam = KamProgress.instance.level;
    final needStars = EconomyRules.starsForTier(tier);
    final needLevel = XpRules.tierLevels[tier - 1];
    final needKam = KamRules.tierGate[tier - 1];
    final ready = HeroProgress.canPromote(heroId);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l.heroTierUpTitle(tier),
          style: StarPath._small.copyWith(color: KamColors.gold),
        ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 14,
          runSpacing: 2,
          children: [
            _Cond(
              l.heroCondStars(stars.clamp(0, needStars), needStars),
              stars >= needStars,
            ),
            _Cond(l.heroCondLevel(level, needLevel), level >= needLevel),
            _Cond(l.heroCondKam(kam, needKam), kam >= needKam),
            _StoryCond(heroId: heroId, tier: tier),
          ],
        ),
        const SizedBox(height: 8),
        _ReadyButton(
          label: l.heroTierUp,
          ready: ready,
          action: () => HeroProgress.promote(heroId),
          done: l.heroTierUpDone(tier),
        ),
      ],
    );
  }
}

/// Şartlar tamamsa parlayan düğme: kahramanı açar ya da kademe atlatır.
class _ReadyButton extends StatefulWidget {
  const _ReadyButton({
    required this.label,
    required this.ready,
    required this.action,
    required this.done,
  });

  final String label;
  final bool ready;
  final Future<bool> Function() action;

  /// Başarınca gösterilen not.
  final String done;

  @override
  State<_ReadyButton> createState() => _ReadyButtonState();
}

class _ReadyButtonState extends State<_ReadyButton> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    final done = widget.done;
    setState(() => _busy = true);
    final ok = await widget.action();
    if (mounted) setState(() => _busy = false);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        parchmentSnack(
          ok
              ? done
              : tx(
                  'Olmadı. Bağlantını denetleyip yeniden dene.',
                  'That did not work. Check your connection and try again.',
                ),
          warn: !ok,
        ),
      );
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 260),
    child: KamFrame(
      enabled: widget.ready,
      selected: widget.ready,
      semanticLabel: widget.label,
      onTap: widget.ready ? _run : null,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Text(
        kamUpper(context, widget.label),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: KamFonts.title,
          fontWeight: FontWeight.w700,
          fontSize: 15,
          letterSpacing: 1.5,
          color: widget.ready ? KamColors.gold : KamColors.boneDim,
          shadows: const [Shadow(color: Colors.black, blurRadius: 4)],
        ),
      ),
    ),
  );
}

/// Dolan/dolmayan şart satırı.
class _Cond extends StatelessWidget {
  const _Cond(this.text, this.ok);

  final String text;
  final bool ok;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        ok ? Icons.check_circle : Icons.radio_button_unchecked,
        size: 16,
        color: ok ? KamColors.gold : KamColors.boneDim,
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          text,
          style: StarPath._small.copyWith(
            color: ok ? KamColors.bone : KamColors.boneDim,
          ),
        ),
      ),
    ],
  );
}

/// Hikaye şartı (Murat 24 Ara): ekibe katıldığı bölüm ya da yan hikayesinin
/// o kademeye denk bölümü.
class _StoryCond extends StatelessWidget {
  const _StoryCond({required this.heroId, required this.tier});

  final String heroId;
  final int tier;

  @override
  Widget build(BuildContext context) {
    final join = tier == 1 ? joinChapterOf(heroId) : null;
    final String text;
    if (join != null) {
      final c = storyChapters.firstWhere((c) => c.id == join);
      final name = c.book == 0
          ? tx('Önsöz ${c.index}', 'Prologue ${c.index}')
          : '${c.book}.${c.index}';
      text = tx('Hikaye: $name bitince', 'Story: finish $name');
    } else if ((readySideStoryOf(heroId)?.written ?? 0) >= tier) {
      text = tx('Yan hikaye: $tier. bölüm', 'Side story: episode $tier');
    } else {
      text = tx(
        'Yan hikaye: $tier. bölüm (yakında)',
        'Side story: episode $tier (coming soon)',
      );
    }
    return _Cond(text, HeroProgress.storyAllows(heroId, tier));
  }
}

class _Star extends StatelessWidget {
  const _Star({required this.filled, required this.row});

  final bool filled;
  final int row;

  @override
  Widget build(BuildContext context) {
    final asset = !filled
        ? UiAsset.starEmpty
        : const [UiAsset.starBronze, UiAsset.starGold, UiAsset.starSpirit][row];
    final color = !filled
        ? const Color(0xFF4A3A2A)
        : const [Color(0xFFB07A3E), KamColors.gold, Color(0xFFDDEBF5)][row];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: SlotIcon(
        asset,
        filled ? Icons.star_rounded : Icons.star_outline_rounded,
        size: 24,
        color: color,
      ),
    );
  }
}
