/// Savaş sonu raporu (Murat 17 Ara): kim ne kadar hasar verdi, ne kadar
/// aldı, kaç düşman düşürdü, savaşın yıldızı kim. Sayılar savaş boyunca
/// motorun olaylarından toplanır; motorun kendisi değişmez.
library;

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/theme.dart';
import '../app/widgets/parchment.dart';
import 'battle_hud.dart';

/// Bir kahramanın savaş boyu sayıları.
class UnitTally {
  int dealt = 0;
  int taken = 0;
  int healed = 0;
  int kills = 0;
  int crits = 0;
  int toz = 0;

  /// Yıldız puanı: verilen hasar esas; düşürmek, iyileştirmek ve ayakta
  /// kalıp darbe karşılamak da sayılır.
  double get score => dealt + 0.6 * healed + 0.25 * taken + 200.0 * kills;
}

class BattleStats {
  final Map<String, UnitTally> _by = {};
  final Map<String, String> _lastHitter = {};

  UnitTally of(String unitId) => _by.putIfAbsent(unitId, UnitTally.new);

  void reset() {
    _by.clear();
    _lastHitter.clear();
  }

  void add(BattleState s, List<BattleEvent> events) {
    for (final e in events) {
      switch (e) {
        case DamageDealt(:final sourceId, :final targetId, :final amount):
          if (e.miss) break;
          final src = s.unitById(sourceId);
          final dst = s.unitById(targetId);
          of(targetId).taken += amount;
          // Dosta vuruş (Öfke körlüğü, Kargaşa) verilen hasara yazılmaz.
          if (src != null && dst != null && src.side != dst.side) {
            of(sourceId).dealt += amount;
            if (e.crit) of(sourceId).crits++;
            _lastHitter[targetId] = sourceId;
          }
        case HpLost(:final unitId, :final amount):
          of(unitId).taken += amount;
        case UnitHealed(:final unitId, :final amount):
          of(unitId).healed += amount;
        case TozUsed(:final unitId):
          of(unitId).toz++;
        case UnitDied(:final unitId, :final sacrificed):
          final killer = _lastHitter[unitId];
          if (!sacrificed && killer != null) of(killer).kills++;
        default:
          break;
      }
    }
  }

  /// Savaşın yıldızı: kazanan taraftan en yüksek puan (berabere ise iki
  /// taraftan); kimse bir şey yapmadıysa null.
  Unit? star(BattleState s) {
    final w = s.outcome?.winner;
    Unit? best;
    var bestScore = 0.0;
    for (final side in Side.values) {
      if (w != null && side != w) continue;
      for (final u in s.sideOf(side).units) {
        final sc = of(u.id).score;
        if (sc > bestScore) {
          bestScore = sc;
          best = u;
        }
      }
    }
    return best;
  }
}

const _dealtColor = Color(0xFFB8402A);
const _takenColor = Color(0xFF6B5641);
const _healColor = Color(0xFF4F6E34);

/// Savaş sonu parşömeni. true: aynı takımlarla tekrar, false: takım seçimi.
Future<bool?> showBattleReport(
  BuildContext context, {
  required BattleState state,
  required BattleStats stats,
  required String title,
  required Map<Side, String> sideNames,
}) {
  return showParchmentDialog<bool>(
    context,
    barrierDismissible: false,
    title: title,
    content: BattleReportView(state: state, stats: stats, sideNames: sideNames),
    actions: const [
      ParchmentAction('Takım seçimine dön', false),
      ParchmentAction('Aynı takımlarla tekrar', true, primary: true),
    ],
  );
}

class BattleReportView extends StatelessWidget {
  const BattleReportView({
    super.key,
    required this.state,
    required this.stats,
    required this.sideNames,
  });

  final BattleState state;
  final BattleStats stats;
  final Map<Side, String> sideNames;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final star = stats.star(s);
    final all = [for (final side in Side.values) ...s.sideOf(side).units];
    final maxDealt = all.fold(1, (m, u) => max(m, stats.of(u.id).dealt));
    final maxTaken = all.fold(1, (m, u) => max(m, stats.of(u.id).taken));
    final maxHealed = all.fold(1, (m, u) => max(m, stats.of(u.id).healed));
    final top = max(maxDealt, max(maxTaken, maxHealed));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Tur ${s.round} · ${s.sira} sıra',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: KamColors.inkDim),
        ),
        if (star != null) ...[
          const SizedBox(height: 10),
          _StarBlock(unit: star, tally: stats.of(star.id)),
        ],
        const SizedBox(height: 10),
        const _Legend(),
        for (final side in Side.values) ...[
          const SizedBox(height: 10),
          _SideHeader(
            sideNames[side] ?? side.name,
            winner: s.outcome?.winner == side,
          ),
          for (final u in s.sideOf(side).units)
            _UnitRow(
              unit: u,
              tally: stats.of(u.id),
              top: top,
              star: u.id == star?.id,
            ),
        ],
      ],
    );
  }
}

class _StarBlock extends StatelessWidget {
  const _StarBlock({required this.unit, required this.tally});

  final Unit unit;
  final UnitTally tally;

  @override
  Widget build(BuildContext context) {
    final lines = [
      if (tally.dealt > 0) '${tally.dealt} hasar verdi',
      if (tally.kills > 0) '${tally.kills} düşman düşürdü',
      if (tally.healed > 0) '${tally.healed} can iyileştirdi',
      if (tally.taken > 0) '${tally.taken} hasar karşıladı',
      if (tally.crits > 0) '${tally.crits} kritik vuruş',
    ];
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0x22B8402A),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0x88A9824A), width: 1.5),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 70,
            height: 70 * HeroFrameCard.ratio,
            child: HeroFrameCard(
              team: unit.def.team,
              element: unit.def.element,
              role: unit.def.role,
              name: heroName(unit),
              art: heroArt(unit),
              focus: heroFocus(unit),
              compact: true,
              glowColor: Hud.gold,
              strongGlow: true,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.star, size: 16, color: KamColors.kilimRed),
                    SizedBox(width: 4),
                    Text(
                      'SAVAŞIN YILDIZI',
                      style: TextStyle(
                        fontFamily: KamFonts.title,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        letterSpacing: 1,
                        color: KamColors.kilimRed,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  heroName(unit).toUpperCase(),
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w900,
                    fontSize: 19,
                    color: KamColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                for (final l in lines.take(4))
                  Text(l, style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 14, height: 6, color: c),
        const SizedBox(width: 4),
        Text(
          t,
          style: const TextStyle(fontSize: 11.5, color: KamColors.inkDim),
        ),
      ],
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        item(_dealtColor, 'verdiği hasar'),
        item(_takenColor, 'aldığı hasar'),
        item(_healColor, 'iyileştirme'),
      ],
    );
  }
}

class _SideHeader extends StatelessWidget {
  const _SideHeader(this.name, {required this.winner});

  final String name;
  final bool winner;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.only(bottom: 3),
    margin: const EdgeInsets.only(bottom: 4),
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(color: KamColors.inkDim.withValues(alpha: 0.5)),
      ),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            name.toUpperCase(),
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w900,
              fontSize: 13.5,
              letterSpacing: 1,
              color: KamColors.ink,
            ),
          ),
        ),
        if (winner)
          const Text(
            'KAZANAN',
            style: TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w900,
              fontSize: 11,
              letterSpacing: 1,
              color: KamColors.kilimRed,
            ),
          ),
      ],
    ),
  );
}

class _UnitRow extends StatelessWidget {
  const _UnitRow({
    required this.unit,
    required this.tally,
    required this.top,
    required this.star,
  });

  final Unit unit;
  final UnitTally tally;
  final int top;
  final bool star;

  @override
  Widget build(BuildContext context) {
    final dead = !unit.isAlive;
    Widget bar(int v, Color c, double h) => SizedBox(
      height: 13,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = (box.maxWidth - 46) * (v / top).clamp(0.0, 1.0);
          return Row(
            children: [
              Container(
                width: max(w, 2),
                height: h,
                decoration: BoxDecoration(
                  color: c,
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '$v',
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1,
                  color: c,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          );
        },
      ),
    );
    final idle = tally.dealt == 0 && tally.taken == 0 && tally.healed == 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Opacity(opacity: dead ? 0.55 : 1, child: RoundFace(unit, size: 38)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        heroName(unit),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: dead ? KamColors.inkDim : KamColors.ink,
                        ),
                      ),
                    ),
                    if (star)
                      const Padding(
                        padding: EdgeInsets.only(left: 3),
                        child: Icon(
                          Icons.star,
                          size: 14,
                          color: KamColors.kilimRed,
                        ),
                      ),
                    const SizedBox(width: 6),
                    if (tally.kills > 0) _tag('${tally.kills} düşürdü', true),
                    if (dead) _tag('düştü', false),
                  ],
                ),
                const SizedBox(height: 2),
                if (idle)
                  const Text(
                    'Savaşa girmedi',
                    style: TextStyle(fontSize: 11.5, color: KamColors.inkDim),
                  )
                else ...[
                  bar(tally.dealt, _dealtColor, 6),
                  bar(tally.taken, _takenColor, 4),
                  if (tally.healed > 0) bar(tally.healed, _healColor, 4),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Widget _tag(String text, bool strong) => Container(
  margin: const EdgeInsets.only(left: 6),
  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
  decoration: BoxDecoration(
    color: strong ? const Color(0x22B8402A) : const Color(0x14000000),
    borderRadius: BorderRadius.circular(3),
    border: Border.all(
      color: strong ? KamColors.kilimRed : KamColors.inkDim,
      width: 0.8,
    ),
  ),
  child: Text(
    text,
    style: TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      color: strong ? KamColors.kilimRed : KamColors.inkDim,
    ),
  ),
);
