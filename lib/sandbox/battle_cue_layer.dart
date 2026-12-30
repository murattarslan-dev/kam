/// Kural bildirimlerinin ekrandaki yüzü: sıra (CueQueue), arenanın
/// üstündeki şerit, süren kural rozetleri ve hasar dökümü.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/heroes/hero_catalog.dart';
import '../app/l10n/tx.dart';
import '../app/theme.dart';
import '../app/ui_assets.dart';
import '../app/widgets/parchment.dart';
import 'battle_cues.dart';
import 'battle_hud.dart';
import 'status_info.dart';
import 'texts.dart';

/// Bildirimleri tek tek gösterir; savaşı bekletmez, üst üste bindirmez.
/// Yetişemeyen önemsizler atlanır (görülmüş sayılmaz, sonra yine çıkar).
class CueQueue extends ChangeNotifier {
  CueQueue({required this.onLabel});

  /// Tekrarlayan bildirim: kahramanın üstünde yalnız adı.
  final void Function(BattleCue cue) onLabel;

  static const maxWaiting = 2;

  /// Savaş açılırken oyuncu zaten düşünür: süren kuralların hepsi sığsın.
  static const maxOpening = 6;

  BattleCue? current;
  final _waiting = <BattleCue>[];
  final _seen = <String>{};
  Timer? _timer;
  DateTime _shownAt = DateTime(0);

  void reset() {
    _timer?.cancel();
    _timer = null;
    current = null;
    _waiting.clear();
    _seen.clear();
    notifyListeners();
  }

  /// [importantOnly]: öğretici sürerken yalnız kaçırılmaması gerekenler.
  void offer(
    BattleCue cue, {
    bool importantOnly = false,
    bool opening = false,
  }) {
    final always = cue.level == CueLevel.always;
    if (!always && _seen.contains(cue.key)) {
      if (cue.level == CueLevel.label) onLabel(cue);
      return;
    }
    if (importantOnly && !always) return;
    if (current?.key == cue.key && current?.body == cue.body) return;
    final same = _waiting.indexWhere((c) => c.key == cue.key);
    if (same >= 0) {
      _waiting[same] = cue;
      return;
    }
    if (current == null) {
      _show(cue);
      return;
    }
    if (_waiting.length >= (opening ? maxOpening : maxWaiting)) {
      if (!always) return;
      final drop = _waiting.indexWhere((c) => c.level != CueLevel.always);
      _waiting.removeAt(drop < 0 ? 0 : drop);
    }
    _waiting.add(cue);
    // Bekleyen varsa ekrandaki kısa süresini doldurunca yer açar.
    _arm();
  }

  void _show(BattleCue cue) {
    current = cue;
    _seen.add(cue.key);
    _shownAt = DateTime.now();
    _arm();
    notifyListeners();
  }

  /// Metin uzadıkça uzun kalır; bekleyen varsa kısalır.
  static Duration stay(BattleCue cue, {required bool waiting}) {
    final ms = (1400 + cue.body.length * 32).clamp(2400, 4600);
    return Duration(milliseconds: waiting ? (ms * 0.6).round() : ms);
  }

  void _arm() {
    _timer?.cancel();
    final left =
        stay(current!, waiting: _waiting.isNotEmpty) -
        DateTime.now().difference(_shownAt);
    _timer = Timer(left.isNegative ? Duration.zero : left, _next);
  }

  void _next() {
    if (_waiting.isEmpty) {
      current = null;
      _timer = null;
      notifyListeners();
    } else {
      _show(_waiting.removeAt(0));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Bildirim şeridi: yüz (ya da simge), kuralın adı, ne olduğu.
class CueBanner extends StatelessWidget {
  const CueBanner(this.cue, {super.key, this.unit});

  final BattleCue cue;
  final Unit? unit;

  @override
  Widget build(BuildContext context) {
    final edge = cue.side == null || cue.mine
        ? Hud.gold
        : const Color(0xFFE0604A);
    return Semantics(
      liveRegion: true,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 440),
        padding: const EdgeInsets.fromLTRB(7, 6, 12, 6),
        decoration: BoxDecoration(
          color: Hud.leatherDeep.withValues(alpha: 0.93),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: edge, width: 1.4),
          boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black87)],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 40,
              child: unit == null
                  ? (cue.icon == Icons.blur_on
                            ? uiImage(UiAsset.kutOrb, cacheWidth: 160)
                            : null) ??
                        Icon(cue.icon, size: 26, color: edge)
                  : Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Hud.leather,
                            border: Border.all(color: edge, width: 1.4),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: HeroFace(unit!),
                        ),
                        Positioned(
                          right: -4,
                          bottom: -3,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Hud.leatherDeep,
                              border: Border.all(color: edge, width: 1),
                            ),
                            child: Icon(cue.icon, size: 12, color: edge),
                          ),
                        ),
                      ],
                    ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    kamUpper(context, cue.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w900,
                      fontSize: 11.5,
                      color: edge,
                    ),
                  ),
                  Text(
                    cue.body,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.25,
                      color: Hud.bone,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------
// Rozetler

typedef _Badge = ({Widget Function(double size) glyph, Widget row});

const _treeRules = {BattleRule.treeTall, BattleRule.barkSkin};

/// Kahramanın üstündeki bütün işaretler: pasifi, şu an işleyen kurallar
/// (Ağaç Boyu, öz beslemesi, dolunay...) ve etkiler.
List<_Badge> _badgesOf(Battle battle, Unit unit) {
  _Badge badge(
    IconData icon,
    Color color,
    String title,
    String body, {
    String? note,
  }) {
    Widget glyph(double size) => badgeGlyph(icon, color, color, size: size);
    return (glyph: glyph, row: infoRow(glyph(26), title, body, note: note));
  }

  final rules = battle.activeRulesOf(unit);
  // Ağaç Boyu'nun iki hali pasifin kendisi: ayrı satır olmaz, pasif satırı
  // arenadaki simgeyi taşır ve hangi halde olduğunu yazar.
  final tree = rules.where((r) => _treeRules.contains(r.rule)).firstOrNull;
  return [
    if (unit.def.passive case final p?)
      badge(
        tree == null ? Icons.auto_awesome : ruleIcon(tree.rule),
        tree == null ? Hud.gold : ruleColor(tree.rule),
        sourceName(p.id),
        passiveDescription(appL, p, unit.tier),
        note: switch (tree?.rule) {
          BattleRule.treeTall => tx(
            'Pasif · şu an saldırısı fazla.',
            'Passive · right now its attack is up.',
          ),
          BattleRule.barkSkin => tx(
            'Pasif · şu an daha az hasar alıyor.',
            'Passive · right now it takes less damage.',
          ),
          _ => tx('Pasif: savaş boyu açıktır.', 'Passive: always on.'),
        },
      ),
    for (final r in rules.where((r) => !_treeRules.contains(r.rule)))
      badge(
        ruleIcon(r.rule),
        ruleColor(r.rule),
        ruleTitle(r.rule),
        activeRuleText(battle.state, unit, r),
      ),
    for (final st in unit.statuses)
      (
        glyph: (size) => statusGlyph(st.kind, size: size, source: st.source),
        row: statusRow(st),
      ),
  ];
}

/// Kahramanın rozet sırası. Hangisine dokunulursa dokunulsun hepsi tek
/// parşömende listelenir (Murat 23 Ara); rakibinki de okunur.
class HeroBadges extends StatelessWidget {
  const HeroBadges(this.battle, this.unit, {super.key, this.size = 20});

  final Battle battle;
  final Unit unit;
  final double size;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Semantics(
      button: true,
      label: tx('Kahramanın işaretleri', 'Hero\'s signs'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showHeroBadges(context, battle, unit),
        child: Row(
          children: [
            for (final b in _badgesOf(battle, unit))
              Padding(padding: const EdgeInsets.all(2), child: b.glyph(size)),
          ],
        ),
      ),
    ),
  );
}

Future<void> showHeroBadges(BuildContext context, Battle battle, Unit unit) {
  final rows = [for (final b in _badgesOf(battle, unit)) b.row];
  return showParchmentSheet<void>(
    context,
    title: heroDisplayName(unit.def.id),
    builder: (_) =>
        ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: rows),
  );
}

Future<void> _showNote(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String body,
  String? note,
}) => showParchmentSheet<void>(
  context,
  builder: (_) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 26, color: KamColors.kilimRed),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: _head),
            Text(body, style: _ink),
            if (note != null)
              Text(
                note,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: KamColors.kilimRed,
                ),
              ),
          ],
        ),
      ),
    ],
  ),
);

const _head = TextStyle(
  fontFamily: KamFonts.title,
  fontWeight: FontWeight.w800,
  fontSize: 15,
  color: KamColors.ink,
);
const _ink = TextStyle(fontSize: 13, height: 1.3, color: KamColors.ink);

/// Kut'a dokununca: ne kazandırdığı.
Future<void> showKutNote(BuildContext context, Battle battle, Side side) {
  final kut = battle.state.sideOf(side).kut;
  final p = cuePct(battle.kutPowerOf(side));
  return _showNote(
    context,
    icon: Icons.blur_on,
    title: 'Kut: $kut / ${Rules.kutCap}',
    body: tx(
      'Elde tutulan her Kut takımı güçlendirir. Şu an takım $p fazla vuruyor, '
          '$p az hasar alıyor. Kut harcandıkça bu güç de azalır.',
      'Every Kut held strengthens the team. Right now it hits $p harder and '
          'takes $p less damage. Spending Kut lowers this power.',
    ),
    note: tx(
      'Her sıra +${Rules.kutPerSira}, düşman düşürünce +${Rules.kutPerKill}. '
          'Sıra başında ${Rules.kutInterestThreshold} ya da fazlası varsa '
          '+${Rules.kutInterest} daha.',
      '+${Rules.kutPerSira} each turn, +${Rules.kutPerKill} for felling an enemy. '
          '+${Rules.kutInterest} more if you start the turn with ${Rules.kutInterestThreshold} or more.',
    ),
  );
}

/// Tahmini hasar (düz saldırı ya da Güçlü vuruş) ve dökümü.
({int damage, List<DamageFactor> trace}) attackPreview(
  Battle battle,
  Unit attacker,
  Unit target, {
  bool power = false,
}) {
  final trace = <DamageFactor>[];
  final boost = <DamageFactor>[];
  final damage = battle.damageOf(
    attacker,
    target,
    multiplier:
        battle.attackMultiplierOf(attacker, trace: boost) *
        (power ? 1 + Rules.powerStrikeBonus : 1),
    trace: trace,
  );
  if (power) {
    boost.add(
      const DamageFactor(
        DamageFactorKind.attackBonus,
        Rules.powerStrikeBonus,
        source: Battle.powerStrikeCause,
      ),
    );
  }
  return (damage: damage, trace: [...trace, ...boost]);
}

Future<void> showDamageSheet(
  BuildContext context,
  Battle battle,
  Unit attacker,
  Unit target, {
  bool power = false,
}) {
  final preview = attackPreview(battle, attacker, target, power: power);
  final coverer = battle.covererOf(target);
  Widget row(String label, String value, Color color, {bool strong = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(child: Text(label, style: strong ? _head : _ink)),
            const SizedBox(width: 8),
            Text(
              value,
              style: TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w800,
                fontSize: strong ? 17 : 13.5,
                color: color,
              ),
            ),
          ],
        ),
      );
  return showParchmentSheet<void>(
    context,
    builder: (_) => SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${heroDisplayName(attacker.def.id)} › ${heroDisplayName(target.def.id)}',
            style: _head,
          ),
          const SizedBox(height: 4),
          for (final l in damageLines(preview.trace))
            row(l.label, l.value, switch (l.up) {
              null => KamColors.ink,
              true => const Color(0xFF3F6B22),
              false => KamColors.kilimRed,
            }),
          const Divider(color: Colors.black38, height: 14),
          row(
            tx('Tahmini hasar', 'Expected damage'),
            kamNum(preview.damage),
            KamColors.ink,
            strong: true,
          ),
          const SizedBox(height: 4),
          if (coverer != null)
            Text(
              tx(
                '${heroDisplayName(coverer.def.id)} araya girip bunun yarısını üstlenecek.',
                '${heroDisplayName(coverer.def.id)} will step in and take half of this.',
              ),
              style: _ink,
            ),
          Text(
            tx(
              'Kritik vuruş bunu artırır; darbe ıskalarsa hasar vermez.',
              'A critical hit raises it; a miss deals nothing.',
            ),
            style: const TextStyle(fontSize: 11.5, color: KamColors.kilimRed),
          ),
        ],
      ),
    ),
  );
}
