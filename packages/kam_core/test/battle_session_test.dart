import 'dart:convert';
import 'dart:math';

import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

/// İstemci gibi oynar: sunucunun kaydını alır, kendi tarafında botla hamle
/// seçer, her hamleyi sunucuya (handleAction) yollar; günlüğü sunucu tutar
/// (Edge işlevinin battle_moves'a yazdığı gibi).
({List<Map<String, Object?>> log, Map<String, Object?> last}) playOut(
  Map<String, Object?> record, {
  int seed = 1,
  List<Object?> opening = const [],
}) {
  final rec = BattleRecord.fromJson(record);
  final local = Battle.start(rec.setup());
  final me = Bot(Side.a, seed: seed);
  final log = <Map<String, Object?>>[];
  for (final m in opening) {
    final act = decodeAction(((m as Map)['m'] as Map).cast<String, Object?>());
    expect(local.apply(act).accepted, isTrue);
    log.add(encodeAction(act));
  }
  Map<String, Object?> last = {};
  var guard = 0;
  while (!local.state.isOver && guard++ < 2000) {
    expect(local.state.current, Side.a);
    final tried = <String>{};
    BattleAction a;
    // Kabul edilen bir hamle bulana dek (istemci de reddedileni göndermez).
    while (true) {
      a = guard > 1500 ? Pass(Side.a) : me.next(local, tried);
      final probe = Battle.replay(rec.setup(), [
        for (final m in log) decodeAction(m),
      ]);
      if (probe.apply(a).accepted) break;
      if (a is Pass) fail('Pass reddedildi');
    }
    final out = handleAction(
      state: null,
      action: 'battle_move',
      args: {
        'record': record,
        'log': log,
        'action': encodeAction(a),
        'n': log.length + 1,
      },
      now: 0,
      seed: guard,
    );
    expect(out.error, isNull);
    last = out.result;
    for (final m in out.result['moves'] as List) {
      final mm = (m as Map).cast<String, Object?>();
      final act = decodeAction((mm['m'] as Map).cast<String, Object?>());
      expect(local.apply(act).accepted, isTrue);
      expect(mm['h'], local.state.hash, reason: 'özet eşleşmeli');
      expect(mm['n'], log.length + 1);
      log.add(encodeAction(act));
    }
  }
  return (log: log, last: last);
}

void main() {
  test('hazırlık savaşı sunucuda: bot sunucuda oynar, sonuç çıkar', () {
    final d = PlayerData()..granted.addAll(['bozkurt', 'tulpar', 'abra']);
    final start = handleAction(
      state: d.toJson(),
      action: 'battle_start',
      args: {
        'kind': 'practice',
        'team': ['bozkurt', 'tulpar', 'abra'],
        'rival': ['dagHani', 'itbarak', 'sahmeran'],
        'first': 'a',
        'difficulty': 'orta',
      },
      now: 0,
      seed: 7,
    );
    expect(start.error, isNull);
    final record = (start.result['record'] as Map).cast<String, Object?>();
    // Kayıt JSON'a girip çıkabilmeli (battles.setup jsonb).
    final again = jsonDecode(jsonEncode(record)) as Map<String, Object?>;
    final r = playOut(again);
    expect(r.last['over'], isTrue);
    expect(r.last.containsKey('rewards'), isFalse);
  });

  test('tam gelişmiş kadro: sahip olunmayan kahramanlar en üstte girer', () {
    void isMaxed(SideSetup s) {
      expect(s.miracles, allMiracles);
      for (final u in [...s.field, ...s.bench]) {
        expect(u.ownedTier, 3);
        expect(u.bonusStars, 5);
        expect(u.hpRatio, 1);
        expect(
          u.baseStats?.hp ?? u.def.baseStats.hp,
          u.def.baseStats.scaled(levelStatFactor(50)).hp,
        );
      }
    }

    ActionOutcome run(String action, Map<String, Object?> args) => handleAction(
      state: PlayerData().toJson(),
      action: action,
      args: args,
      now: 0,
      seed: 7,
    );
    const team = ['bozkurt', 'tulpar', 'abra', 'dagHani'];

    // Dostluk: kendi kadrosunda sahipsiz kahraman reddedilir.
    expect(run('pvp_side', {'team': team, 'full': true}).error, 'bad_team');
    final side = run('pvp_side', {'team': team, 'full': true, 'maxed': true});
    expect(side.error, isNull);
    isMaxed(
      decodeSide(
        (side.result['side'] as Map).cast<String, Object?>(),
        heroById: coreHeroOf,
        tozById: coreTozOf,
      ),
    );
    expect(
      run('pvp_side', {
        'team': ['bozkurt', 'bozkurt'],
        'maxed': true,
      }).error,
      'bad_team',
    );

    BattleRecord record(ActionOutcome o) {
      expect(o.error, isNull);
      return BattleRecord.fromJson(
        (o.result['record'] as Map).cast<String, Object?>(),
      );
    }

    // Kopya: takımı hiç olmayan rakip de tam gelişmiş beşliyle çıkar.
    final copy = record(
      run('battle_start', {
        'kind': 'copy',
        'team': team,
        'maxed': true,
        'rivalState': PlayerData().toJson(),
      }),
    ).setup();
    isMaxed(copy.a);
    isMaxed(copy.b);
    expect(copy.b.field.length + copy.b.bench.length, 5);

    // Hazırlık: rakibin kademe ve seviyesi oyuncunun seçtiği gibi kalır.
    final prep = record(
      run('battle_start', {
        'kind': 'practice',
        'team': team,
        'rival': ['itbarak'],
        'rivalTier': 1,
        'rivalLevel': 1,
        'maxed': true,
      }),
    ).setup();
    isMaxed(prep.a);
    expect(prep.b.field.single.ownedTier, 1);
  });

  test('hikaye savaşı: kadroyu bölüm kurar, Ö1 oynanıp biter', () {
    final start = handleAction(
      state: null,
      action: 'battle_start',
      args: {'kind': 'story', 'story': 'p1_yilki'},
      now: 0,
      seed: 1,
    );
    expect(start.error, isNull);
    final record = (start.result['record'] as Map).cast<String, Object?>();
    expect(record['story'], 'p1_yilki');
    final r = playOut(record);
    expect(r.last['over'], isTrue);
  });

  test('yanlış numara, rakibin tarafı ve geçersiz hamle reddedilir', () {
    final record = BattleRecord(
      kind: 'hikaye',
      story: 'p1_yilki',
      humans: {Side.a},
      botSide: Side.b,
    ).toJson();
    ActionOutcome move(BattleAction a, int n) => handleAction(
      state: null,
      action: 'battle_move',
      args: {'record': record, 'log': [], 'action': encodeAction(a), 'n': n},
      now: 0,
      seed: 1,
    );
    expect(move(Pass(Side.a), 2).error, 'move_no');
    expect(move(Pass(Side.b), 1).error, 'not_your_side');
    expect(
      move(Attack(Side.a, attackerId: 'a0', targetId: 'a1'), 1).error,
      startsWith('rejected:'),
    );
    expect(move(Pass(Side.a), 1).error, isNull);
  });

  test('bilinmeyen hikaye savaşı ve sahipsiz takım kurulamaz', () {
    final bad = handleAction(
      state: null,
      action: 'battle_start',
      args: {'kind': 'story', 'story': 'yok'},
      now: 0,
      seed: 1,
    );
    expect(bad.error, 'bad_story');
    final empty = handleAction(
      state: null,
      action: 'battle_start',
      args: {
        'kind': 'practice',
        'team': [],
        'rival': ['abra'],
      },
      now: 0,
      seed: 1,
    );
    expect(empty.error, 'bad_team');
  });

  test('ganimetli savaş bitince ödülü sunucu hesaplar', () {
    final d = PlayerData()..granted.addAll(['bozkurt', 'tulpar', 'abra']);
    final rec = startBattle(
      d,
      {
        'kind': 'practice',
        'team': ['bozkurt', 'tulpar', 'abra'],
        'rival': ['itbarak'],
        'first': 'a',
      },
      0,
      Random(3),
    );
    final rewarded = BattleRecord(
      kind: rec.kind,
      setupJson: rec.setupJson,
      humans: rec.humans,
      botSide: rec.botSide,
      rewards: true,
    );
    final r = playOut(rewarded.toJson());
    expect(r.last['over'], isTrue);
    final rw = BattleRewards.fromJson(
      (r.last['rewards'] as Map).cast<String, Object?>(),
    );
    expect(rw.heroes.keys, containsAll(['bozkurt', 'tulpar', 'abra']));
  });

  group('yenilgide gelişim', () {
    // İlk hamlede vurur, sonra hep pas geçip yenilir (hiç katkı vermeyen XP
    // almaz); son hamlenin sonucunu ve verisini döndürür.
    ActionOutcome lose(PlayerData d, Map<String, Object?> args) {
      final start = handleAction(
        state: d.toJson(),
        action: 'battle_start',
        args: args,
        now: 0,
        seed: 1,
      );
      expect(start.error, isNull);
      final record = (start.result['record'] as Map).cast<String, Object?>();
      final setup = BattleRecord.fromJson(record).setup();
      final hit = Attack(
        Side.a,
        attackerId: Battle.start(setup).state.sideOf(Side.a).units.first.id,
        targetId: Battle.start(setup).state.sideOf(Side.b).units.first.id,
      );
      final log = [
        for (final m in start.result['moves'] as List) (m as Map)['m'],
      ];
      for (var guard = 0; guard < 300; guard++) {
        final out = handleAction(
          state: d.toJson(),
          action: 'battle_move',
          args: {
            'record': record,
            'log': log,
            'action': encodeAction(guard == 0 ? hit : const Pass(Side.a)),
            'n': log.length + 1,
          },
          now: 0,
          seed: 1,
        );
        expect(out.error, isNull);
        for (final m in out.result['moves'] as List) {
          log.add((m as Map)['m']);
        }
        if (out.result['over'] == true) {
          expect(out.result['winner'], 'b');
          return out;
        }
      }
      fail('savaş bitmedi');
    }

    PlayerData at(String chapter) => PlayerData()
      ..granted.addAll(coreHeroById.keys)
      ..storyDone = storyChapterIds.indexOf(chapter);
    const story = {'kind': 'story', 'story': 'b1_yutpa'};

    test('geçilmemiş bölümde yenilen de XP alır, ganimet almaz', () {
      final d = at('b1_5');
      final out = lose(d, story);
      final rw = BattleRewards.fromJson(
        (out.result['rewards'] as Map).cast<String, Object?>(),
      );
      expect(rw.heroes, isNotEmpty);
      expect(rw.heroes.values.every((h) => h.gain.total > 0), isTrue);
      expect(rw.kamGain, greaterThan(0));
      expect(rw.loot.isEmpty, isTrue);
      final after = out.data;
      expect(after.kamXp, d.kamXp + rw.kamGain);
      expect(after.storyDone, d.storyDone);
    });

    test('geçilmiş bölüm bir şey kazandırmaz', () {
      final out = lose(at('b1_6'), story);
      expect(out.result.containsKey('rewards'), isFalse);
    });

    test("Üç Dünya'da yenilen bir şey almaz", () {
      final d = at('b1_5')..storyDone = storyChapterIds.length;
      final out = lose(d, {
        'kind': 'world',
        'world': World.values.firstWhere((w) => !w.remainingHp).name,
        'team': [
          coreHeroById.values
              .firstWhere(World.values.firstWhere((w) => !w.remainingHp).allows)
              .id,
        ],
      });
      expect(out.result.containsKey('rewards'), isFalse);
    });
  });

  test('ilk sıra bottaysa açılışta bot oynar', () {
    final d = PlayerData()..granted.addAll(['bozkurt']);
    final out = handleAction(
      state: d.toJson(),
      action: 'battle_start',
      args: {
        'kind': 'practice',
        'team': ['bozkurt'],
        'rival': ['itbarak', 'abra'],
        'first': 'b',
      },
      now: 0,
      seed: 5,
    );
    final opening = out.result['moves'] as List;
    expect(opening, isNotEmpty);
    final r = playOut(
      (out.result['record'] as Map).cast<String, Object?>(),
      opening: opening,
    );
    expect(r.last['over'], isTrue);
  });

  test('mucizeler hikaye ilerlemesiyle açılır', () {
    expect(unlockedMiraclesFor(0), isEmpty);
    final afterB1 = storyChapterIds.indexOf('b1_9') + 1;
    expect(unlockedMiraclesFor(afterB1).length, 3);
    expect(unlockedMiraclesFor(storyChapterIds.length).length, 9);
  });

  test('PvP: taraflar sunucudan, hamleler doğrulanır, ödül iki oyuncuya', () {
    final pa = PlayerData()..granted.addAll(['bozkurt', 'tulpar']);
    final pb = PlayerData()..granted.addAll(['abra', 'itbarak']);
    Map<String, Object?> side(PlayerData d, List<String> team) =>
        (handleAction(
                  state: d.toJson(),
                  action: 'pvp_side',
                  args: {'team': team, 'full': false},
                  now: 0,
                  seed: 1,
                ).result['side']
                as Map)
            .cast<String, Object?>();
    expect(
      handleAction(
        state: pa.toJson(),
        action: 'pvp_side',
        args: {
          'team': ['abra'],
        },
        now: 0,
        seed: 1,
      ).error,
      'bad_team',
    );
    final setup = {
      'v': wireVersion,
      'mode': 'pvp',
      'seed': 99,
      'first': 'a',
      'a': side(pa, ['bozkurt', 'tulpar']),
      'b': side(pb, ['abra', 'itbarak']),
    };
    final local = Battle.start(decodeSetup(setup, heroById: coreHeroOf));
    final bots = {Side.a: Bot(Side.a, seed: 1), Side.b: Bot(Side.b, seed: 2)};
    final log = <Map<String, Object?>>[];
    Map<String, Object?> last = {};
    var guard = 0;
    while (!local.state.isOver && guard++ < 3000) {
      final me = local.state.current;
      // Rakibin hamlesi reddedilir.
      final wrong = handleAction(
        state: null,
        action: 'pvp_move',
        args: {
          'setup': setup,
          'log': log,
          'side': me.other.name,
          'action': encodeAction(Pass(me)),
          'n': log.length + 1,
        },
        now: 0,
        seed: 1,
      );
      expect(wrong.error, 'not_your_side');
      BattleAction a;
      final tried = <String>{};
      while (true) {
        a = guard > 2500 ? Pass(me) : bots[me]!.next(local, tried);
        final probe = Battle.replay(decodeSetup(setup, heroById: coreHeroOf), [
          for (final m in log) decodeAction(m),
        ]);
        if (probe.apply(a).accepted) break;
      }
      final out = handleAction(
        state: null,
        action: 'pvp_move',
        args: {
          'setup': setup,
          'log': log,
          'side': me.name,
          'action': encodeAction(a),
          'n': log.length + 1,
        },
        now: 0,
        seed: 1,
      );
      expect(out.error, isNull);
      expect((out.result['moves'] as List).length, 1);
      expect(local.apply(a).accepted, isTrue);
      log.add(encodeAction(a));
      last = out.result;
    }
    expect(last['over'], isTrue);
    for (final (d, s) in [(pa, 'a'), (pb, 'b')]) {
      final r = handleAction(
        state: d.toJson(),
        action: 'battle_settle',
        args: {'setup': setup, 'log': log, 'side': s, 'pvp': true},
        now: 0,
        seed: 3,
      );
      expect(r.error, isNull);
      expect((r.result['heroes'] as Map), isNotEmpty);
    }
  });

  test('PvP süre aşımı: yalnız sunucu izin verince rakibin adına', () {
    final setup = {
      'v': wireVersion,
      'mode': 'pvp',
      'seed': 5,
      'first': 'a',
      'a': encodeSide(
        SideSetup(
          field: [UnitSetup(def: coreHeroById['bozkurt']!)],
          bench: const [],
          miracles: const {},
        ),
      ),
      'b': encodeSide(
        SideSetup(
          field: [UnitSetup(def: coreHeroById['abra']!)],
          bench: const [],
          miracles: const {},
        ),
      ),
    };
    ActionOutcome claim(bool ok) => handleAction(
      state: null,
      action: 'pvp_move',
      args: {
        'setup': setup,
        'log': [],
        'side': 'b',
        'action': encodeAction(SiraTimeout(Side.a)),
        'n': 1,
        'timeoutOk': ok,
      },
      now: 0,
      seed: 1,
    );
    expect(claim(false).error, 'not_your_side');
    expect(claim(true).error, isNull);
  });

  test('dijital kopya: rakibin kayıtlı takımı sunucudan, bot oynar', () {
    final me = PlayerData()..granted.addAll(['bozkurt', 'tulpar']);
    final rival = PlayerData()
      ..granted.addAll(['abra'])
      ..teams['pvp'] = ['abra'];
    final out = handleAction(
      state: me.toJson(),
      action: 'battle_start',
      args: {
        'kind': 'copy',
        'team': ['bozkurt', 'tulpar'],
        'rivalState': rival.toJson(),
      },
      now: 0,
      seed: 2,
    );
    expect(out.error, isNull);
    final rec = BattleRecord.fromJson(
      (out.result['record'] as Map).cast<String, Object?>(),
    );
    expect(rec.setup().b.field.single.def.id, 'abra');
    final none = handleAction(
      state: me.toJson(),
      action: 'battle_start',
      args: {
        'kind': 'copy',
        'team': ['bozkurt'],
        'rivalState': PlayerData().toJson(),
      },
      now: 0,
      seed: 2,
    );
    expect(none.error, 'no_team');
  });

  test('turnuva lig maçı: taraflar sunucudan, rakip yoksa ayna', () {
    final me = PlayerData()..granted.addAll(['bozkurt']);
    final side =
        (handleAction(
                  state: me.toJson(),
                  action: 'pvp_side',
                  args: {
                    'team': ['bozkurt'],
                    'full': true,
                  },
                  now: 0,
                  seed: 1,
                ).result['side']
                as Map)
            .cast<String, Object?>();
    final out = handleAction(
      state: me.toJson(),
      action: 'battle_start',
      args: {
        'kind': 'tournament',
        'mySide': side,
        'rivalSide': null,
        'meta': {
          'tour': {'event': 'e', 'match': 'm'},
        },
      },
      now: 0,
      seed: 4,
    );
    expect(out.error, isNull);
    final rec = BattleRecord.fromJson(
      (out.result['record'] as Map).cast<String, Object?>(),
    );
    expect(rec.meta['tour'], isNotNull);
    expect(rec.setup().b.field.single.def.id, 'bozkurt');
    final r = playOut(rec.toJson());
    expect(r.last['over'], isTrue);
  });
}
