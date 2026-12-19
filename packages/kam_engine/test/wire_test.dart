import 'dart:convert';

import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

HeroDef? _hero(String id) {
  for (final h in Roster.all) {
    if (h.id == id) return h;
  }
  return null;
}

const _manual = TozDef(
  id: 'denemeTozu',
  kutCost: 3,
  cooldown: 99,
  target: TozTarget.none,
  effects: [],
);

SideSetup _side(Iterable<HeroDef> heroes, {bool gear = false}) {
  final us = [
    for (final (i, h) in heroes.indexed)
      UnitSetup(
        def: h,
        ownedTier: 1 + i % 3,
        bonusStars: i == 2 ? 3 : 0,
        hpRatio: i == 1 ? 0.75 : 1,
        baseStats: h.baseStats.scaled(1.1),
        gear: gear && i == 0
            ? const TozGear(siraHeal: 0.03, critBonus: 0.05, manual: _manual)
            : TozGear.none,
      ),
  ];
  return SideSetup(
    field: us.take(3).toList(),
    bench: us.skip(3).toList(),
    miracles: {MiracleId.akSu, MiracleId.kargasa},
  );
}

void main() {
  test('hamleler JSON üzerinden gidip gelince aynı kalır', () {
    final actions = <BattleAction>[
      const Attack(Side.a, attackerId: 'a0', targetId: 'b1'),
      const UseToz(Side.b, unitId: 'b2', index: 3, targetId: 'a1'),
      const UseToz(Side.b, unitId: 'b2', index: 1),
      const Evolve(Side.a, unitId: 'a2'),
      const Swap(Side.a, fieldUnitId: 'a0', benchUnitId: 'a3'),
      const Deploy(Side.b, benchUnitId: 'b4', slot: 2),
      const Withdraw(Side.a, unitId: 'a1'),
      const CastMiracle(Side.b, miracle: MiracleId.kokBagi, targetId: 'a0'),
      const Pass(Side.a),
      const SiraTimeout(Side.b),
      const Retreat(Side.a),
      const RetreatAnswer(Side.b, allow: false),
    ];
    for (final a in actions) {
      final j = encodeAction(a);
      final back = decodeAction(
        (jsonDecode(jsonEncode(j)) as Map).cast<String, Object?>(),
      );
      expect(encodeAction(back), j);
      expect(back.runtimeType, a.runtimeType);
    }
  });

  test('bilinmeyen hamle ve sürüm reddedilir', () {
    expect(
      () => decodeAction({'t': 'uc', 's': 'a'}),
      throwsA(isA<WireFormatException>()),
    );
    expect(
      () => decodeSetup({'v': 999}, heroById: _hero),
      throwsA(isA<WireFormatException>()),
    );
  });

  test('aynı kurulum ve hamle günlüğü iki cihazda aynı hâli verir', () {
    final setup = BattleSetup(
      mode: BattleMode.pvp,
      seed: 20261219,
      firstSide: Side.b,
      gentleman: Side.a,
      toreExempt: Side.b,
      a: _side(Roster.all.take(5), gear: true),
      b: _side(Roster.all.skip(9).take(5)),
    );
    final host = Battle.start(setup);
    final wire = jsonEncode(encodeSetup(setup));
    final guest = Battle.start(
      decodeSetup(
        (jsonDecode(wire) as Map).cast<String, Object?>(),
        heroById: _hero,
        tozById: (id) => id == _manual.id ? _manual : null,
      ),
    );
    expect(guest.state.hash, host.state.hash);

    final bots = {
      Side.a: Bot(Side.a, personality: BotPreset.akinci.personality, seed: 1),
      Side.b: Bot(Side.b, personality: BotPreset.bilge.personality, seed: 2),
    };
    var moves = 0;
    while (!host.state.isOver && moves < 2000) {
      final side = host.state.current;
      final sira = host.state.sira;
      final tried = <String>{};
      var guard = 0;
      while (!host.state.isOver &&
          host.state.current == side &&
          host.state.sira == sira) {
        final action = guard++ > 60
            ? Pass(side)
            : bots[side]!.next(host, tried);
        if (!host.apply(action).accepted) continue;
        moves++;
        final sent = jsonEncode(encodeAction(action));
        final got = decodeAction(
          (jsonDecode(sent) as Map).cast<String, Object?>(),
        );
        expect(guest.apply(got).accepted, isTrue);
        expect(guest.state.hash, host.state.hash, reason: 'hamle $moves');
      }
    }
    expect(host.state.isOver, isTrue);
    expect(guest.state.outcome!.winner, host.state.outcome!.winner);
  });
}
