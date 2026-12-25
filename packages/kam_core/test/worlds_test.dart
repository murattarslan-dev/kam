import 'dart:math';

import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

/// 22 Aralık 2026 salı, 15:00 (Türkiye).
final _now = DateTime.utc(2026, 12, 22, 12).millisecondsSinceEpoch;
const _day = Duration.millisecondsPerDay;

Map<String, Object?> _state({int? done, Map<String, Object?>? worlds}) => {
  'unlocked': ['kambar', 'tulpar', 'huma', 'abra', 'dagHani'],
  'xp': {
    for (final h in ['kambar', 'tulpar', 'huma', 'abra', 'dagHani'])
      h: xpForLevel(50),
  },
  'health': {
    'dagHani': [100, _now],
  },
  'story': {
    'done': done ?? storyChapterIds.length,
    'loot': done ?? storyChapterIds.length,
    'lootV': storyLootVersion,
  },
  if (worlds != null) 'worlds': worlds,
};

ActionOutcome _act(
  Map<String, Object?> state,
  String action,
  Map<String, Object?> args, {
  int? now,
  int seed = 1,
}) => handleAction(
  state: state,
  action: action,
  args: args,
  now: now ?? _now,
  seed: seed,
);

ActionOutcome _start(Map<String, Object?> s, String world, List<String> team) =>
    _act(s, 'battle_start', {'kind': 'world', 'world': world, 'team': team});

BattleRecord _record(ActionOutcome o) =>
    BattleRecord.fromJson(Map<String, Object?>.from(o.result['record'] as Map));

/// Savaşı sunucu eylemleriyle sonuna dek oynar.
ActionOutcome _play(
  Map<String, Object?> s,
  ActionOutcome start, {
  bool Function(ActionOutcome)? until,
}) {
  final rec = _record(start);
  final log = <Object?>[
    for (final m in start.result['moves'] as List) (m as Map)['m'],
  ];
  final bot = Bot(Side.a, seed: 3);
  for (var i = 0; i < 400; i++) {
    final b = Battle.replay(rec.setup(), [
      for (final m in log) decodeAction(Map<String, Object?>.from(m as Map)),
    ]);
    final out = _act(s, 'battle_move', {
      'record': rec.toJson(),
      'log': log,
      'action': encodeAction(bot.next(b, <String>{})),
      'n': log.length + 1,
    });
    expect(out.error, isNull);
    log.addAll([for (final m in out.result['moves'] as List) (m as Map)['m']]);
    if (until?.call(out) ?? false) return out;
    if (out.result['over'] == true) return out;
  }
  fail('savaş bitmedi');
}

void main() {
  test('hafta pazartesi 00.00 (Türkiye) döner', () {
    final sun = DateTime.utc(2026, 12, 27, 20, 59).millisecondsSinceEpoch;
    expect(WorldRules.weekOf(_now), 20261221);
    expect(WorldRules.weekOf(sun), 20261221);
    expect(WorldRules.weekOf(sun + 60000), 20261228);
    expect(WorldRules.untilReset(sun), const Duration(minutes: 1));
  });

  test('hikaye bitmeden kapalı', () {
    final s = _state(done: 10);
    expect(_start(s, 'ucmag', ['tulpar']).error, 'world_locked');
    expect(_act(s, 'world_skip', {'world': 'ucmag'}).error, 'world_locked');
  });

  test('takım kuralı: Tamag Yeraltı, Uçmağ Gök, Bozkır hepsi', () {
    final s = _state();
    expect(_start(s, 'tamag', ['tulpar']).error, 'team_rule');
    expect(_start(s, 'tamag', ['kambar']).error, isNull);
    expect(_start(s, 'ucmag', ['tulpar', 'kambar']).error, 'team_rule');
    expect(_start(s, 'ucmag', ['tulpar', 'huma', 'abra']).error, isNull);
    expect(_start(s, 'bozkir', ['dagHani', 'kambar', 'huma']).error, isNull);
    expect(_start(s, 'bozkir', ['semruk']).error, 'bad_team');
  });

  test("yalnız Bozkır'da mevcut canla girilir", () {
    final b = _record(_start(_state(), 'bozkir', ['dagHani']));
    expect(b.team.single.hpRatio, lessThan(0.01));
    final t = _record(_start(_state(), 'tamag', ['kambar']));
    expect(t.team.single.hpRatio, 1);
  });

  test('boss kayıttan aynı kurulur', () {
    for (final w in World.values) {
      final id = w == World.tamag ? 'kambar' : 'tulpar';
      final rec = _record(
        _start(
          _state(
            worlds: {
              'week': WorldRules.weekOf(_now),
              'floors': {w.name: 9},
              'best': {w.name: 9},
            },
          ),
          w.name,
          [id],
        ),
      );
      final foe = rec.setup().b.field.single;
      expect(foe.def.isBoss, isTrue, reason: w.name);
      expect(
        Battle.start(BattleRecord.fromJson(rec.toJson()).setup()).state.hash,
        Battle.start(rec.setup()).state.hash,
      );
    }
  });

  test('geçilen bölüm ilerler, ganimet ve XP verir', () {
    final s = _state();
    final out = _play(s, _start(s, 'ucmag', ['tulpar', 'huma', 'abra']));
    expect(out.result['winner'], 'a');
    final d = out.data;
    expect(d.worldFloor(World.ucmag, _now), 2);
    expect(d.worldFloor(World.tamag, _now), 1);
    expect(d.akce, 50);
    expect(d.shards.values.fold(0, (a, b) => a + b), 3);
    final rw = BattleRewards.fromJson(
      Map<String, Object?>.from(out.result['rewards'] as Map),
    );
    expect(rw.loot.akce, 50);
    expect(rw.kamGain, greaterThan(0));
    for (final id in rw.loot.shards.keys) {
      expect(coreHeroById[id]!.team, Team.gok);
    }
    // Tam canla girilen dünyada savaş dışı can değişmez.
    expect(out.result['hp'], isNull);
  });

  test("yenilgi ilerletmez; Bozkır'da kalan can yazılır", () {
    final s = _state(
      worlds: {
        'week': WorldRules.weekOf(_now),
        'floors': {'bozkir': 60},
        'best': {'bozkir': 60},
      },
    );
    final out = _play(s, _start(s, 'bozkir', ['kambar', 'dagHani']));
    expect(out.result['winner'], isNot('a'));
    expect(out.result['rewards'], isNull);
    expect(out.result['hp'], isTrue);
    expect(out.data.worldFloor(World.bozkir, _now), 61);
    expect(out.data.akce, 0);
    expect(out.data.hpRatio(coreHeroById['kambar']!, _now), lessThan(1));
  });

  test('haftada başa sarar; hızlı git atlananların ganimetini verir', () {
    final s = _state(
      worlds: {
        'week': WorldRules.weekOf(_now),
        'floors': {'tamag': 12},
        'best': {'tamag': 12},
      },
    );
    expect(_act(s, 'world_skip', {'world': 'tamag'}).error, 'no_skip');
    final later = _now + 7 * _day;
    expect(PlayerData.fromJson(s).worldFloor(World.tamag, later), 1);
    final out = _act(s, 'world_skip', {'world': 'tamag'}, now: later);
    expect(out.error, isNull);
    expect(out.data.worldFloor(World.tamag, later), 13);
    expect(out.result['from'], 1);
    expect(out.result['to'], 12);
    expect(out.data.akce, greaterThan(12 * 50));
    expect(out.data.chests[ChestKind.daily], 1);
    // İkinci kez alınamaz.
    expect(
      _act(out.data.toJson(), 'world_skip', {
        'world': 'tamag',
      }, now: later).error,
      'no_skip',
    );
  });

  test('savaş sürerken hafta dönerse yeni hafta ilerlemez', () {
    final d = PlayerData.fromJson(_state());
    final next = _now + 7 * _day;
    d.finishFloor(World.tamag, 5, WorldRules.weekOf(_now), next, Random(1));
    expect(d.worldFloor(World.tamag, next), 1);
    expect(d.worldRecord(World.tamag), 5);
  });

  test("Bozkır'dan yarıda çıkmak canı geri getirmez", () {
    final s = _state();
    bool hurt(ActionOutcome o) =>
        o.data.missingHp(coreHeroById['kambar']!, _now) > 0;

    // Savaş bitmeden, ilk can kaybında çıkılıyor.
    final out = _play(s, _start(s, 'bozkir', ['kambar']), until: hurt);
    expect(out.result['over'], isFalse);
    expect(out.result['hp'], isTrue);
    expect(hurt(out), isTrue);

    // Uçmağ tam canla oynanır; can hiç yazılmaz.
    final up = _play(s, _start(s, 'ucmag', ['huma']));
    expect(up.result['hp'], isNull);
  });

  test("boss sandık ve takımın Önder'inden bir parça verir", () {
    for (final (w, ids) in [
      (World.tamag, {'yelbegen'}),
      (World.ucmag, {'merkut'}),
      (World.bozkir, {'yelbegen', 'merkut', 'bozkurt'}),
    ]) {
      final d = PlayerData.fromJson(_state());
      final (loot, chests, _) = d.finishFloor(
        w,
        10,
        WorldRules.weekOf(_now),
        _now,
        Random(4),
      );
      expect(chests, [ChestKind.daily]);
      expect(loot.shards.values.single, 1);
      expect(ids, contains(loot.shards.keys.single));
    }
  });

  test("Tamag'ın ilk bölümleri yalnız Kambar'la geçilir (her hafta)", () {
    final kambar = coreHeroById['kambar']!;
    for (var f = 1; f <= WorldRules.soloFloors; f++) {
      var wins = 0;
      const games = 100;
      for (var g = 0; g < games; g++) {
        final b = Battle.start(
          worldSetup(
            world: World.tamag,
            floor: f,
            week: 20261221 + 7 * g,
            seed: g,
            team: [
              UnitSetup(
                def: kambar,
                baseStats: kambar.baseStats.scaled(levelStatFactor(8)),
              ),
            ],
            miracles: unlockedMiraclesFor(storyChapterIds.length),
          ),
        );
        final bots = {
          Side.a: Bot(Side.a, difficulty: BotDifficulty.orta, seed: g),
          Side.b: Bot(Side.b, seed: g + 1),
        };
        var sira = -1, steps = 0;
        var tried = <String>{};
        while (!b.state.isOver) {
          expect(steps++, lessThan(5000));
          if (b.state.sira != sira) {
            sira = b.state.sira;
            tried = {};
          }
          b.apply(bots[b.state.current]!.next(b, tried));
        }
        if (b.state.outcome!.winner == Side.a) wins++;
      }
      // İlk altısı rahat; son ikisi zorlar ama tekrar denemeyle geçilir
      // (150 maçta ölçülen: 1-6 %91-99, 7 %72, 8 %59).
      final least = f <= 6 ? 0.8 : 0.45;
      expect(wins / games, greaterThanOrEqualTo(least), reason: '$f. bölüm');
    }
  });

  test('rakipler sonsuz güçlenir', () {
    double power(int f) => [
      for (final u in worldFoes(World.ucmag, f, 20261221))
        u.baseStats!.attack / u.def.baseStats.attack,
    ].first;
    expect(power(60), greaterThan(power(45)));
    expect(power(200), greaterThan(power(100)));
  });
}
