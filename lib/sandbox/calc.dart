/// Test aracı: motorun hesapladığı her şeyi açıkça gösterir (takım canı ve
/// gücü, saldırı dökümü, savunma, hasar tablosu), doğru mu diye bakmak için.
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import 'heroes.dart';
import 'texts.dart';

String _n(Unit u) => heroById[u.def.id]?.name ?? u.def.id;

String _pct(double v) => '${v >= 0 ? '+' : ''}${(v * 100).round()}%';

/// Saldırı yüzdesinin kalemleri; motorun effectiveAttack mantığının aynısı.
List<(String, double)> attackParts(Battle b, Unit u) {
  final parts = <(String, double)>[];
  for (final s in u.statuses) {
    if (s.kind == StatusKind.attackBuff) {
      parts.add(('Etki: ${sourceName(s.source)}', s.value));
    }
  }
  if (u.def.team == Team.yeralti && u.hpRatio < Rules.yeraltiLowHpThreshold) {
    parts.add(('Yeraltı: Gözü kara', Rules.yeraltiGozuKaraBonus));
  }
  final side = b.state.sideOf(u.side);
  final allies = side.field.where((x) => x.id != u.id).toList();
  if (!side.passivesSuppressed) {
    for (final a in allies) {
      final p = a.def.passive;
      if (p == null || p.kind != PassiveKind.allyAttackAura) continue;
      final v = p.valuesFor(a.tier);
      final low = u.hpRatio < p.threshold;
      parts.add((
        'Pasif: ${_n(a)}${low ? ' (eşik altı)' : ''}',
        low ? v[1] : v[0],
      ));
    }
  }
  final feeders = b.feedersOf(u);
  if (feeders.isNotEmpty) {
    parts.add((
      'Besleme: ${elementName(feeders.first.def.element)}›${elementName(u.def.element)}${feeders.first.onField ? '' : ' (yedekten)'}',
      Rules.elementFeedBonus,
    ));
  }
  return parts;
}

class _SideSummary {
  _SideSummary(Battle b, Side side) {
    final f = b.state.sideOf(side).field.toList();
    hp = f.fold(0, (a, u) => a + u.hp);
    maxHp = f.fold(0, (a, u) => a + u.maxHp);
    attack = f.fold(0.0, (a, u) => a + b.effectiveAttack(u));
    alive = b.state.sideOf(side).units.where((u) => u.isAlive).length;
    final all = b.state.sideOf(side).units;
    allHp = all.where((u) => u.isAlive).fold(0, (a, u) => a + u.hp);
  }

  late int hp;
  late int maxHp;
  late double attack;
  late int alive;
  late int allHp;

  double get pct => maxHp == 0 ? 0 : hp * 100 / maxHp;
}

Future<void> showCalc(BuildContext context, Battle b) {
  final s = b.state;
  final a = _SideSummary(b, Side.a);
  final o = _SideSummary(b, Side.b);
  final diff = (a.pct - o.pct).abs();
  final verdict = diff < Rules.drawMarginPercent
      ? 'berabere (fark ${diff.toStringAsFixed(1)} < ${Rules.drawMarginPercent})'
      : (a.pct > o.pct ? 'Sen kazanırsın' : 'Rakip kazanır');

  Widget table(List<List<String>> rows, {List<int>? flex}) => Table(
    defaultColumnWidth: const IntrinsicColumnWidth(),
    border: TableBorder.symmetric(
      inside: const BorderSide(color: Colors.white10),
    ),
    children: [
      for (final (i, r) in rows.indexed)
        TableRow(
          decoration: i == 0
              ? const BoxDecoration(color: Colors.white10)
              : null,
          children: [
            for (final c in r)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Text(
                  c,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: i == 0 ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
          ],
        ),
    ],
  );

  Widget h(String t) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 4),
    child: Text(
      t,
      style: const TextStyle(
        fontWeight: FontWeight.bold,
        color: Color(0xFFF0C674),
      ),
    ),
  );

  List<Widget> unitsBlock(Side side) {
    final out = <Widget>[];
    for (final u in s.sideOf(side).units) {
      final parts = attackParts(b, u);
      final sumPct = parts.fold(0.0, (x, p) => x + p.$2);
      final base = u.stats.attack + u.flatAttackBonus;
      out.add(
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            '${_n(u)} · ${tierRoman[u.tier - 1]} · ${switch (u.location) {
              UnitLocation.field => 'sahada',
              UnitLocation.bench => 'yedekte',
              UnitLocation.withdrawn => 'çekildi',
              UnitLocation.dead => 'ölü',
            }}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      );
      out.add(
        Text(
          'Can ${u.hp}/${u.maxHp} (%${(u.hpRatio * 100).toStringAsFixed(1)}) · '
          'temel ${u.baseStats.hp}×${Rules.tierStatFactor(u.tier, bonusStars: u.bonusStars).toStringAsFixed(2)}\n'
          'Saldırı: ${u.stats.attack}'
          '${u.flatAttackBonus != 0 ? ' + ${u.flatAttackBonus} (ek)' : ''}'
          ' × (1 ${_pct(sumPct)}) = ${(base * (1 + sumPct)).toStringAsFixed(1)}'
          ' (motor: ${b.effectiveAttack(u).toStringAsFixed(1)})\n'
          'Savunma: ${u.stats.defense}'
          '${u.def.team == Team.yer ? ' · Tevazu: alınan hasar −${(Rules.yerTevazuReduction * 100).round()}%' : ''}'
          '${u.def.team == Team.gok ? ' · Kibir: canı düşük düşman vurursa −${(Rules.gokKibirDefensePenalty * 100).round()}%' : ''}',
          style: const TextStyle(fontSize: 11.5, color: Colors.white70),
        ),
      );
      for (final p in parts) {
        out.add(
          Text(
            '   • ${p.$1}: ${_pct(p.$2)}',
            style: const TextStyle(fontSize: 11, color: Colors.white54),
          ),
        );
      }
    }
    return out;
  }

  List<Widget> damageBlock(Side from) {
    final atk = s.sideOf(from).field.toList();
    final def = s.sideOf(from.other).field.toList();
    if (atk.isEmpty || def.isEmpty) return [const Text('—')];
    return [
      const Text(
        'Hücre: hasar (element çarpanı) · kritikte ×1,5 · ıska/kritik şansı %3',
        style: TextStyle(fontSize: 11, color: Colors.white54),
      ),
      const SizedBox(height: 4),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: table([
          ['Vuran ↓ / Hedef ›', for (final d in def) '${_n(d)}\n${d.hp} can'],
          for (final x in atk)
            [
              '${_n(x)} (${elementName(x.def.element)})',
              for (final d in def)
                () {
                  final dmg = b.damageOf(x, d);
                  final m = Battle.elementMultiplier(
                    x.def.element,
                    d.def.element,
                  );
                  final eff = b.effectiveDefense(d, x);
                  return '$dmg ×$m\nsv ${eff.toStringAsFixed(0)}'
                      '${dmg >= d.hp ? ' ÖLDÜRÜR' : ''}';
                }(),
            ],
        ]),
      ),
    ];
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.9,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hesaplar · Tur ${s.round}, sıra ${s.sira}',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              h('Takımlar'),
              table([
                ['', 'Sen', 'Rakip'],
                ['Sahadaki can', '${a.hp}/${a.maxHp}', '${o.hp}/${o.maxHp}'],
                [
                  'Can yüzdesi',
                  a.pct.toStringAsFixed(1),
                  o.pct.toStringAsFixed(1),
                ],
                [
                  'Sahadaki toplam saldırı',
                  a.attack.toStringAsFixed(0),
                  o.attack.toStringAsFixed(0),
                ],
                ['Canlı kahraman (saha+yedek)', '${a.alive}', '${o.alive}'],
                ['Canlıların toplam canı', '${a.allHp}', '${o.allHp}'],
                ['Kut', '${s.sideOf(Side.a).kut}', '${s.sideOf(Side.b).kut}'],
                [
                  'Kullanılan mucize',
                  s
                      .sideOf(Side.a)
                      .usedMiracles
                      .keys
                      .map(miracleName)
                      .join(', '),
                  s
                      .sideOf(Side.b)
                      .usedMiracles
                      .keys
                      .map(miracleName)
                      .join(', '),
                ],
              ]),
              const SizedBox(height: 4),
              Text(
                '25. tur şimdi bitse: $verdict',
                style: const TextStyle(fontSize: 12),
              ),
              Text(
                'Durum hash (PvP eşleşme kontrolü): ${s.hash.toRadixString(16)}',
                style: const TextStyle(fontSize: 11, color: Colors.white38),
              ),
              h('Hasar tablosu: sen › rakip'),
              ...damageBlock(Side.a),
              h('Hasar tablosu: rakip › sen'),
              ...damageBlock(Side.b),
              h('Formül'),
              const Text(
                'hasar = saldırı × 100/(100+savunma) × element (üstün ×1,5, '
                'karşıt ×0,5) × kritik × (Yer ise 0,85) × (1 − hasar azaltma); '
                'aşağı yuvarlanır, en az 1.',
                style: TextStyle(fontSize: 11.5, color: Colors.white70),
              ),
              h('Kahramanlar: sen'),
              ...unitsBlock(Side.a),
              h('Kahramanlar: rakip'),
              ...unitsBlock(Side.b),
            ],
          ),
        ),
      ),
    ),
  );
}
