import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// Boss kuralları (Murat 20 Ara, Erlik).
HeroDef boss({List<BossSkill> skills = const [], PassiveDef? passive}) =>
    HeroDef(
      id: 'erlik',
      team: Team.yeralti,
      element: HeroElement.temur,
      role: Role.onder,
      baseStats: const Stats(hp: 100000, attack: 300, defense: 0),
      passive: passive,
      boss: BossDef(skills: skills),
    );

Battle bossBattle({
  List<BossSkill> skills = const [],
  PassiveDef? passive,
  List<UnitSetup>? aField,
  List<ScenarioEvent> scenario = const [],
}) => battle(
  aField: aField,
  bField: [unit(boss(skills: skills, passive: passive))],
  scenario: scenario,
);

void passBoth(Battle b) {
  b.must(Pass(b.state.current));
  b.must(Pass(b.state.current));
}

void main() {
  test('boss sırada tek saldırı yapar', () {
    final b = bossBattle();
    b.must(const Pass(Side.a));
    b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a0'));
    final again = b.apply(
      const Attack(Side.b, attackerId: 'b0', targetId: 'a1'),
    );
    expect(again.accepted, isFalse);
  });

  test('denetim etkileri boss\'ta bir sıra kısa sürer', () {
    final b = bossBattle(
      scenario: const [ScenarioEvent(id: 'x', when: RoundReached(1), then: [])],
    );
    final e = b.u('b0');
    e.statuses.add(
      Status(
        kind: StatusKind.rooted,
        value: 0,
        ticksLeft: 1,
        tickOn: Side.b,
        source: 'kokBagi',
        sourceSide: Side.a,
      ),
    );
    b.must(const Pass(Side.a)); // _afterAction kısaltır
    expect(e.isRooted, isFalse);
    expect(
      b.apply(const Attack(Side.b, attackerId: 'b0', targetId: 'a0')).accepted,
      isTrue,
    );
  });

  test('zehir boss\'a beşte bir işler', () {
    final b = bossBattle();
    final e = b.u('b0');
    e.statuses.add(
      Status(
        kind: StatusKind.poison,
        value: 0.10,
        ticksLeft: 2,
        tickOn: Side.b,
        source: 'ilkSu',
        sourceSide: Side.a,
      ),
    );
    b.must(const Pass(Side.a));
    expect(e.maxHp - e.hp, (e.maxHp * 0.10 * 0.2).round());
  });

  test(
    'ritim: zincir 2., kazan 3. boss sırasında; kazan önceden duyurulur',
    () {
      final b = bossBattle(
        skills: const [
          BossSkill(
            id: 'zincir',
            kind: BossSkillKind.chain,
            every: 2,
            ticks: 2,
            values: [0.3],
          ),
          BossSkill(
            id: 'kazan',
            kind: BossSkillKind.cauldron,
            every: 3,
            warn: true,
            ticks: 2,
            values: [0.5, 0.04],
          ),
        ],
      );
      b.must(const Pass(Side.a)); // boss sırası 1
      var r = b.must(const Pass(Side.b));
      expect(r.events.whereType<BossTelegraph>(), isEmpty);
      r = b.must(const Pass(Side.a)); // boss sırası 2: zincir
      expect(r.events.whereType<TozUsed>().map((t) => t.tozId), ['zincir']);
      expect(
        b.state
            .sideOf(Side.a)
            .field
            .any((u) => u.statusOf(StatusKind.held) != null),
        isTrue,
      );
      r = b.must(const Pass(Side.b)); // bitişte kazan duyurusu
      expect(r.events.whereType<BossTelegraph>().single.skillId, 'kazan');
      r = b.must(const Pass(Side.a)); // boss sırası 3: kazan
      expect(r.events.whereType<TozUsed>().map((t) => t.tozId), ['kazan']);
      for (final u in b.state.sideOf(Side.a).field) {
        expect(u.hp, lessThan(u.maxHp));
        expect(u.statusOf(StatusKind.poison), isNotNull);
      }
    },
  );

  test(
    'eşik yeteneği bir kez: Kargaşa\'nın gölgesi dostları birbirine vurdurur',
    () {
      final b = bossBattle(
        skills: const [
          BossSkill(id: 'golge', kind: BossSkillKind.chaosShadow, hpBelow: 0.9),
        ],
      );
      b.u('b0').hp = 80000;
      final r = b.must(const Pass(Side.a));
      final hits = r.events
          .whereType<DamageDealt>()
          .where((d) => d.cause == 'golge')
          .toList();
      expect(hits.length, 3);
      for (final h in hits) {
        expect(h.sourceId.startsWith('a'), isTrue);
        expect(h.targetId.startsWith('a'), isTrue);
      }
      passBoth(b);
      expect(b.state.sideOf(Side.a).units.every((u) => u.isAlive), isTrue);
    },
  );

  test('Buraya İnen Benimdir: düşman düşünce can toplar, vuruşu güçlenir', () {
    final b = bossBattle(
      passive: const PassiveDef(
        id: 'buraya',
        kind: PassiveKind.soulHarvest,
        valuesByTier: [
          [0.05, 0.5],
        ],
      ),
      aField: [unit(hero('zayif', hp: 100)), unit(hero('ha1'))],
    );
    b.u('b0').hp = 50000;
    b.must(const Pass(Side.a));
    b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a0'));
    expect(b.u('a0').isAlive, isFalse);
    expect(b.u('b0').hp, 55000);
    expect(b.u('b0').statusOf(StatusKind.empowered)?.value, 0.5);
  });

  test('eşik altı bitirme etkileri boss\'a normal vuruştur', () {
    final b = battle(
      aField: [unit(Roster.bayanay, ownedTier: 3)],
      bField: [unit(boss())],
    );
    final e = b.u('b0')..hp = 10000; // %10
    b.setKut(Side.a, 20);
    final before = e.hp;
    b.must(const UseToz(Side.a, unitId: 'a0', index: 2, targetId: 'b0'));
    final dealt = before - e.hp;
    final normal = b.damageOf(b.u('a0'), e, multiplier: 2);
    expect(dealt, lessThanOrEqualTo((normal * 1.6).round()));
  });

  test('Mergen anı: ok, sersemlik, diriliş, Merküt zorla iner, güç', () {
    final b = bossBattle(
      aField: [unit(hero('ha0')), unit(hero('ha1')), unit(hero('ha2'))],
      scenario: [
        ScenarioEvent(
          id: 'mergen',
          when: const AnyOf([SideDeaths(Side.a, 1), RoundReached(7)]),
          then: [
            const StrikeUnit('b0', 0.30),
            const AddStatus('b0', StatusKind.rooted, 0, 1),
            SpawnUnit(
              Side.a,
              UnitSetup(def: Roster.merkut, id: 'm'),
              force: true,
            ),
            const ReviveFallen(Side.a, 0.5),
            const BuffSide(Side.a, StatusKind.attackBuff, 0.5, 3),
          ],
        ),
      ],
    );
    // Sahada üç canlı varken öldürme yerine 7. tura kadar bekleme:
    // birini öldür, koşul tetiklensin.
    b.must(const Pass(Side.a));
    b.u('a1').hp = 1;
    b.must(const Attack(Side.b, attackerId: 'b0', targetId: 'a1'));
    final e = b.u('b0');
    expect(e.hp, (e.maxHp * 0.70).round());
    expect(e.isRooted, isTrue);
    expect(b.u('m').onField, isTrue);
    expect(b.u('a1').isAlive, isTrue);
    expect(b.u('a1').hpRatio, closeTo(0.5, 0.01));
    expect(b.u('m').statusOf(StatusKind.attackBuff)?.value, 0.5);
    // Sersem boss bir sonraki sırasında saldıramaz.
    b.must(const Pass(Side.b));
    b.must(const Pass(Side.a));
    expect(
      b.apply(const Attack(Side.b, attackerId: 'b0', targetId: 'a0')).accepted,
      isFalse,
    );
    b.must(const Pass(Side.b));
    b.must(const Pass(Side.a));
    expect(e.isRooted, isFalse);
  });
}
