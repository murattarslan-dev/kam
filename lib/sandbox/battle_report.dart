/// Savaş sonu raporu (Murat 17 Ara): kim ne kadar hasar verdi, ne kadar
/// aldı, kaç düşman düşürdü, savaşın yıldızı kim. Sayılar savaş boyunca
/// motorun olaylarından toplanır; motorun kendisi değişmez.
library;

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/heroes/hero_xp.dart';
import '../app/theme.dart';
import '../app/widgets/parchment.dart';
import 'battle_hud.dart';
import 'arena/arena_fx.dart' show arenaMe;
import '../app/l10n/tx.dart';

/// Bir kahramanın savaş boyu sayıları.
class UnitTally {
  /// Düşmana verilen hasar.
  int dealt = 0;

  /// Dosta verilen hasar (Öfke körlüğü, Kargaşa).
  int friendly = 0;

  /// Bunun kendi kusurundan (Öfke körlüğü) gelen kısmı: yıldız puanından
  /// düşer. Kargaşa'da dosta vurmak rakibin mucizesidir, puana yazılmaz.
  int friendlyOwnFault = 0;

  int taken = 0;

  /// Dostlara verdiği şifa (Töz'le, Kan Bedeli'nde kurban olarak); kendine
  /// verdiği hariç.
  int healGiven = 0;

  /// Aldığı şifa (kimden olursa olsun, mucize ve dinlenme dahil).
  int healReceived = 0;
  int kills = 0;
  int crits = 0;
  int toz = 0;

  /// Kime ne kadar hasar verdi (dost ya da düşman), kime ne kadar şifa verdi;
  /// kimlik → miktar.
  final Map<String, int> damageTo = {};
  final Map<String, int> healTo = {};

  /// Yansıtılan hasar (Börü Yüreği); verilen hasarda görünür, puanı
  /// savunmaya yazılır.
  int reflected = 0;

  /// Dostların vuruşuna kattığı ek hasar (buff, aura, besleme, Kan Bedeli).
  int supportDamage = 0;

  /// Hasar azaltmayla önlediği ve alayla üstüne çektiği hasar.
  int defended = 0;

  final Map<String, int> supportTo = {};
  final Map<String, int> defendedFor = {};

  /// Katkı puanının dört başlığı (Murat 17 Ara).
  int get attackPts =>
      dealt - reflected + (ContributionWeights.perKill * kills).round();
  int get supportPts => healGiven + supportDamage;
  int get defensePts => defended + reflected;
  int get minusPts => friendlyOwnFault;

  double get score =>
      ContributionWeights.attack * attackPts +
      ContributionWeights.support * supportPts +
      ContributionWeights.defense * defensePts -
      ContributionWeights.minus * minusPts;
}

/// Katkı puanı ağırlıkları (başta 1:1; denge için yalnız burası değişir).
abstract final class ContributionWeights {
  static const attack = 1.0;
  static const support = 1.0;
  static const defense = 1.0;
  static const minus = 1.0;

  /// Saldırı başlığında düşürülen düşman başına puan.
  static const perKill = 200.0;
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
          if (src == null || dst == null) break;
          final t = of(sourceId);
          t.damageTo[targetId] = (t.damageTo[targetId] ?? 0) + amount;
          if (src.side != dst.side) {
            t.dealt += amount;
            if (e.cause == 'yansima') t.reflected += amount;
            if (e.crit) t.crits++;
            _lastHitter[targetId] = sourceId;
          } else {
            t.friendly += amount;
            if (e.cause != MiracleId.kargasa.name) {
              t.friendlyOwnFault += amount;
            }
          }
        case HpLost(:final unitId, :final amount):
          of(unitId).taken += amount;
        case UnitHealed(:final unitId, :final amount, :final sourceId):
          of(unitId).healReceived += amount;
          if (sourceId != null) {
            final t = of(sourceId);
            // Kendini iyileştirmek takıma destek sayılmaz; dökümde görünür.
            if (sourceId != unitId) t.healGiven += amount;
            t.healTo[unitId] = (t.healTo[unitId] ?? 0) + amount;
          }
        case ContributionEarned(:final unitId, :final amount, :final forUnitId):
          final t = of(unitId);
          if (e.kind == ContributionKind.support) {
            t.supportDamage += amount;
            t.supportTo[forUnitId] = (t.supportTo[forUnitId] ?? 0) + amount;
          } else {
            t.defended += amount;
            t.defendedFor[forUnitId] = (t.defendedFor[forUnitId] ?? 0) + amount;
          }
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
const _friendlyColor = Color(0xFF6E3F7A);

/// Maç sonu XP sonucu (kahraman kimliğiyle).
class XpResult {
  const XpResult({
    required this.gain,
    required this.levelBefore,
    required this.levelAfter,
    this.tierBefore = 1,
    this.tierAfter = 1,
    this.bondBefore,
    this.bondAfter,
  });

  final XpGain gain;
  final int levelBefore;
  final int levelAfter;

  /// Sahip olunan kademe (seviye + kam kapısı).
  final int tierBefore;
  final int tierAfter;

  /// Uyum puanı (0-100).
  final int? bondBefore;
  final int? bondAfter;
}

/// Kamın maç sonu sonucu.
class KamResult {
  const KamResult({
    required this.gain,
    required this.levelBefore,
    required this.levelAfter,
    required this.mertebe,
    this.newMertebe = false,
  });

  final int gain;
  final int levelBefore;
  final int levelAfter;
  final String mertebe;
  final bool newMertebe;
}

/// Savaş sonu ganimeti (Murat 19 Ara); adlar gösterime hazır.
class LootResult {
  const LootResult({
    this.shards = const {},
    this.akce = 0,
    this.ore = const {},
    this.opened = const [],
  });

  /// Kahraman adı → parça.
  final Map<String, int> shards;
  final int akce;

  /// Element adı → cevher.
  final Map<String, int> ore;

  /// Bu ganimetle 10 parçası tamamlanıp açılan kahramanlar.
  final List<String> opened;
}

/// Savaş sonu parşömeni; tek düğme "Çıkış" (false döner).
Future<bool?> showBattleReport(
  BuildContext context, {
  required BattleState state,
  required BattleStats stats,
  Map<String, XpResult> xp = const {},
  KamResult? kam,
  LootResult? loot,
  required String title,
  required Map<Side, String> sideNames,
}) {
  return showParchmentDialog<bool>(
    context,
    barrierDismissible: false,
    title: title,
    content: BattleReportView(
      state: state,
      stats: stats,
      sideNames: sideNames,
      xp: xp,
      kam: kam,
      loot: loot,
    ),
    actions: [
      // Murat 19 Ara: tek "Çıkış" yeter (tekrar/takım seçimi kalktı).
      ParchmentAction(tx('Çıkış', 'Exit'), false, primary: true),
    ],
  );
}

class BattleReportView extends StatelessWidget {
  const BattleReportView({
    super.key,
    required this.state,
    required this.stats,
    required this.sideNames,
    this.xp = const {},
    this.kam,
    this.loot,
  });

  final BattleState state;
  final BattleStats stats;
  final Map<Side, String> sideNames;

  /// Oyuncunun kahramanlarının XP'si (kahraman kimliği → sonuç).
  final Map<String, XpResult> xp;

  /// Kamın kazandığı XP (yalnız oyuncu).
  final KamResult? kam;

  /// Oyuncunun ganimeti.
  final LootResult? loot;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final star = stats.star(s);
    final all = [for (final side in Side.values) ...s.sideOf(side).units];
    final maxDealt = all.fold(1, (m, u) => max(m, stats.of(u.id).dealt));
    final maxTaken = all.fold(1, (m, u) => max(m, stats.of(u.id).taken));
    final maxHealed = all.fold(1, (m, u) => max(m, stats.of(u.id).healGiven));
    final top = max(maxDealt, max(maxTaken, maxHealed));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tx(
            'Tur ${s.round} · ${s.sira} sıra',
            'Round ${s.round} · turn ${s.sira}',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontSize: 13,
            color: KamColors.inkDim,
          ),
        ),
        if (kam case final k?) ...[const SizedBox(height: 4), _kamLine(k)],
        if (loot case final g?) ...[
          const SizedBox(height: 8),
          _LootBlock(loot: g),
        ],
        if (star != null) ...[
          const SizedBox(height: 10),
          _StarBlock(unit: star, tally: stats.of(star.id)),
        ],
        const SizedBox(height: 10),
        const _Legend(),
        const SizedBox(height: 2),
        Text(
          tx(
            'Kahramana dokun: kime ne kadar hasar ve şifa verdi',
            'Tap a hero: how much damage and healing it gave to whom',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: KamColors.inkDim),
        ),
        for (final side in Side.values) ...[
          const SizedBox(height: 10),
          _SideHeader(
            sideNames[side] ?? side.name,
            winner: s.outcome?.winner == side,
          ),
          for (final u in s.sideOf(side).units)
            _UnitRow(
              unit: u,
              state: s,
              tally: stats.of(u.id),
              xp: side == arenaMe ? xp[u.def.id] : null,
              top: top,
              star: u.id == star?.id,
            ),
        ],
      ],
    );
  }
}

class _LootBlock extends StatelessWidget {
  const _LootBlock({required this.loot});

  final LootResult loot;

  @override
  Widget build(BuildContext context) {
    final items = [
      if (loot.akce > 0) '${kamNum(loot.akce)} akçe',
      for (final e in loot.ore.entries)
        tx('${e.value} ${e.key} cevheri', '${e.value} ${e.key} ore'),
      for (final e in loot.shards.entries)
        tx('${e.value} ${e.key} parçası', '${e.value} ${e.key} shards'),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0x22C8892E),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0x88A9824A), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tx('GANİMET', 'SPOILS'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w900,
              fontSize: 13,
              letterSpacing: 1,
              color: KamColors.kilimRed,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            items.join(' · '),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontSize: 13,
              color: KamColors.ink,
            ),
          ),
          for (final name in loot.opened)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                tx(
                  '${name.toUpperCase()} AÇILDI!',
                  '${name.toUpperCase()} UNLOCKED!',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                  color: KamColors.kilimRed,
                ),
              ),
            ),
        ],
      ),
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
      tx(
        'Katkı puanı ${kamNum(tally.score)}',
        'Contribution ${kamNum(tally.score)}',
      ),
      tx(
        'Saldırı ${kamNum(tally.attackPts)}'
            '${tally.kills > 0 ? ' (${tally.kills} düşürme)' : ''}',
        'Attack ${kamNum(tally.attackPts)}'
            '${tally.kills > 0 ? ' (${tally.kills} knockouts)' : ''}',
      ),
      if (tally.supportPts > 0)
        tx(
          'Destek ${kamNum(tally.supportPts)}',
          'Support ${kamNum(tally.supportPts)}',
        ),
      if (tally.defensePts > 0)
        tx(
          'Savunma ${kamNum(tally.defensePts)}',
          'Defense ${kamNum(tally.defensePts)}',
        ),
      if (tally.minusPts > 0)
        tx(
          'Eksi −${kamNum(tally.minusPts)} (dosta hasar)',
          'Minus −${kamNum(tally.minusPts)} (damage to allies)',
        ),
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
                Row(
                  children: [
                    Icon(Icons.star, size: 16, color: KamColors.kilimRed),
                    SizedBox(width: 4),
                    Text(
                      tx('SAVAŞIN YILDIZI', 'STAR OF THE BATTLE'),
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
                for (final l in lines)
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
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontSize: 11.5,
            color: KamColors.inkDim,
          ),
        ),
      ],
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        item(_dealtColor, tx('verdiği hasar', 'damage dealt')),
        item(_takenColor, tx('aldığı hasar', 'damage taken')),
        item(_healColor, tx('verdiği şifa', 'healing given')),
        item(_friendlyColor, tx('dosta hasar', 'damage to allies')),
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
          Text(
            tx('KAZANAN', 'WINNER'),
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

class _UnitRow extends StatefulWidget {
  const _UnitRow({
    required this.unit,
    required this.state,
    required this.tally,
    required this.top,
    required this.star,
    this.xp,
  });

  final XpResult? xp;
  final Unit unit;
  final BattleState state;
  final UnitTally tally;
  final int top;
  final bool star;

  @override
  State<_UnitRow> createState() => _UnitRowState();
}

class _UnitRowState extends State<_UnitRow> {
  bool _open = false;

  /// "Al Karısı 640 · Tepegöz 320" gibi, büyükten küçüğe.
  Widget _breakdown(String label, Map<String, int> m, Color c) {
    final rows = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final me = widget.unit;
    String nameOf(String id) {
      final u = widget.state.unitById(id);
      if (u == null) return id;
      final n = heroName(u);
      if (u.id == me.id) return tx('$n (kendi)', '$n (self)');
      return u.side == me.side ? tx('$n (dost)', '$n (ally)') : n;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label  ',
              style: TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w800,
                color: c,
              ),
            ),
            TextSpan(
              text: [
                for (final r in rows) '${nameOf(r.key)} ${kamNum(r.value)}',
              ].join(' · '),
            ),
          ],
        ),
        style: const TextStyle(fontSize: 11.5, color: KamColors.ink),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.unit;
    final tally = widget.tally;
    final top = widget.top;
    final star = widget.star;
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
                kamNum(v),
                style: TextStyle(
                  fontFamily: KamFonts.title,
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
    final idle =
        tally.dealt == 0 &&
        tally.taken == 0 &&
        tally.healGiven == 0 &&
        tally.friendly == 0;
    final hasDetail =
        tally.damageTo.isNotEmpty ||
        tally.healTo.isNotEmpty ||
        tally.supportTo.isNotEmpty ||
        tally.defendedFor.isNotEmpty;
    final foes = {
      for (final e in tally.damageTo.entries)
        if (widget.state.unitById(e.key)?.side != unit.side) e.key: e.value,
    };
    final mates = {
      for (final e in tally.damageTo.entries)
        if (widget.state.unitById(e.key)?.side == unit.side) e.key: e.value,
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: hasDetail ? () => setState(() => _open = !_open) : null,
      child: Padding(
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 0,
                          runSpacing: 3,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              heroName(unit),
                              style: TextStyle(
                                fontFamily: KamFonts.title,
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: dead ? KamColors.inkDim : KamColors.ink,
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
                            if (tally.kills > 0)
                              _tag(
                                tx(
                                  '${tally.kills} düşürdü',
                                  '${tally.kills} knockouts',
                                ),
                                true,
                              ),
                            if (dead) _tag(tx('düştü', 'fell'), false),
                          ],
                        ),
                      ),
                      if (hasDetail)
                        Icon(
                          _open ? Icons.expand_less : Icons.expand_more,
                          size: 18,
                          color: KamColors.inkDim,
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  if (idle)
                    Text(
                      tx('Savaşa girmedi', 'Did not fight'),
                      style: TextStyle(fontSize: 11.5, color: KamColors.inkDim),
                    )
                  else ...[
                    bar(tally.dealt, _dealtColor, 6),
                    bar(tally.taken, _takenColor, 4),
                    if (tally.healGiven > 0)
                      bar(tally.healGiven, _healColor, 4),
                    if (tally.friendly > 0)
                      bar(tally.friendly, _friendlyColor, 4),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: tx(
                                'Puan ${kamNum(tally.score)}  ',
                                'Points ${kamNum(tally.score)}  ',
                              ),
                              style: const TextStyle(
                                fontFamily: KamFonts.title,
                                fontWeight: FontWeight.w800,
                                color: KamColors.ink,
                              ),
                            ),
                            TextSpan(
                              text: [
                                tx(
                                  'Saldırı ${kamNum(tally.attackPts)}',
                                  'Attack ${kamNum(tally.attackPts)}',
                                ),
                                if (tally.supportPts > 0)
                                  tx(
                                    'Destek ${kamNum(tally.supportPts)}',
                                    'Support ${kamNum(tally.supportPts)}',
                                  ),
                                if (tally.defensePts > 0)
                                  tx(
                                    'Savunma ${kamNum(tally.defensePts)}',
                                    'Defense ${kamNum(tally.defensePts)}',
                                  ),
                                if (tally.minusPts > 0)
                                  tx(
                                    'Eksi −${kamNum(tally.minusPts)}',
                                    'Minus −${kamNum(tally.minusPts)}',
                                  ),
                              ].join(' · '),
                            ),
                          ],
                        ),
                        style: const TextStyle(
                          fontSize: 11,
                          color: KamColors.inkDim,
                        ),
                      ),
                    ),
                  ],
                  if (widget.xp case final x?) _xpLine(x),
                  if (_open) ...[
                    if (foes.isNotEmpty)
                      _breakdown(tx('Hasar ›', 'Damage ›'), foes, _dealtColor),
                    if (mates.isNotEmpty)
                      _breakdown(
                        tx('Dosta ›', 'To allies ›'),
                        mates,
                        _friendlyColor,
                      ),
                    if (tally.healTo.isNotEmpty)
                      _breakdown(
                        tx('Şifa ›', 'Healing ›'),
                        tally.healTo,
                        _healColor,
                      ),
                    if (tally.supportTo.isNotEmpty)
                      _breakdown(
                        tx('Güç kattı ›', 'Empowered ›'),
                        tally.supportTo,
                        _healColor,
                      ),
                    if (tally.defendedFor.isNotEmpty)
                      _breakdown(
                        tx('Korudu ›', 'Protected ›'),
                        tally.defendedFor,
                        _takenColor,
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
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
      fontFamily: KamFonts.title,
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      color: strong ? KamColors.kilimRed : KamColors.inkDim,
    ),
  ),
);

/// "+142 XP  eşit 30 · katkı 98 · yetişme 14  Seviye 4!"
Widget _xpLine(XpResult x) {
  final g = x.gain;
  return Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '+${g.total} XP',
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w800,
              color: Color(0xFF7A5414),
            ),
          ),
          TextSpan(
            text: tx(
              '  eşit ${g.equal} · katkı ${g.contribution}'
                  '${g.catchUp > 0 ? ' · yetişme ${g.catchUp}' : ''}',
              '  equal ${g.equal} · contribution ${g.contribution}'
                  '${g.catchUp > 0 ? ' · catch-up ${g.catchUp}' : ''}',
            ),
          ),
          if (x.levelAfter > x.levelBefore)
            TextSpan(
              text: tx('  Seviye ${x.levelAfter}!', '  Level ${x.levelAfter}!'),
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w800,
                color: KamColors.kilimRed,
              ),
            ),
          if (x.tierAfter > x.tierBefore)
            TextSpan(
              text: tx(
                '  ${x.tierAfter}. kademe açıldı!',
                '  Tier ${x.tierAfter} unlocked!',
              ),
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w800,
                color: KamColors.kilimRed,
              ),
            ),
          if (x.bondAfter case final b? when b != x.bondBefore)
            TextSpan(
              text: tx(
                '  uyum ${x.bondBefore}›$b',
                '  harmony ${x.bondBefore}›$b',
              ),
            ),
        ],
      ),
      style: const TextStyle(fontSize: 11, color: KamColors.inkDim),
    ),
  );
}

/// "Kam +420 XP · Seviye 12 · Alp"
Widget _kamLine(KamResult k) => Text.rich(
  TextSpan(
    children: [
      TextSpan(
        text: 'Kam +${k.gain} XP',
        style: const TextStyle(
          fontFamily: KamFonts.title,
          fontWeight: FontWeight.w800,
          color: Color(0xFF7A5414),
        ),
      ),
      TextSpan(
        text: tx(
          '  Seviye ${k.levelAfter} · ${k.mertebe}',
          '  Level ${k.levelAfter} · ${k.mertebe}',
        ),
      ),
      if (k.levelAfter > k.levelBefore)
        TextSpan(
          text: k.newMertebe
              ? tx('  Yeni mertebe!', '  New rank!')
              : tx('  Seviye atladın!', '  You leveled up!'),
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w800,
            color: KamColors.kilimRed,
          ),
        ),
    ],
  ),
  textAlign: TextAlign.center,
  style: const TextStyle(fontSize: 12, color: KamColors.inkDim),
);
