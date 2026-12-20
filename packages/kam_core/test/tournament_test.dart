import 'dart:math';

import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:test/test.dart';

void main() {
  group('rakip listesi', () {
    List<TourCandidate> field(int n) => [
      for (var i = 0; i < n; i++) TourCandidate('p$i', 1000 - i * 10, 0),
    ];

    test('ortadaki oyuncuya 1 çok güçlü, 1 güçlü, 2 denk, 1 zayıf', () {
      final others = field(40);
      for (var seed = 0; seed < 20; seed++) {
        final o = pickOffers(
          me: 'me',
          myPoints: 805,
          myPower: 0,
          others: others,
          rng: Random(seed),
        );
        expect(o.length, 5);
        expect(o.map((e) => e.$1).toSet().length, 5);
        expect([for (final e in o) e.$2], [
          OfferTier.strong,
          OfferTier.above,
          OfferTier.even,
          OfferTier.even,
          OfferTier.weak,
        ]);
        int pts(String id) => others.firstWhere((c) => c.id == id).points;
        final strong = o.first.$1;
        final weak = o.last.$1;
        // Çok güçlü üsttekilerin en güçlü üçte birinden.
        expect(pts(strong), greaterThanOrEqualTo(930));
        expect(pts(weak), lessThan(805));
      }
    });

    test('lider: üstünde kimse yok, liste yine 5 kişi', () {
      final o = pickOffers(
        me: 'me',
        myPoints: 5000,
        myPower: 0,
        others: field(10),
        rng: Random(1),
      );
      expect(o.length, 5);
      expect(o.any((e) => e.$2 == OfferTier.strong), isFalse);
    });

    test('az katılımcı: olan kadar', () {
      final o = pickOffers(
        me: 'me',
        myPoints: 0,
        myPower: 0,
        others: field(2),
        rng: Random(1),
      );
      expect(o.length, 2);
      expect(
        pickOffers(
          me: 'me',
          myPoints: 0,
          myPower: 0,
          others: const [],
          rng: Random(1),
        ),
        isEmpty,
      );
    });

    test('eşit puanda savaş gücü ayırır', () {
      final o = pickOffers(
        me: 'me',
        myPoints: 0,
        myPower: 500,
        others: [
          for (var i = 0; i < 12; i++) TourCandidate('p$i', 0, i * 100),
        ],
        rng: Random(3),
      );
      expect(o.length, 5);
      expect(o.first.$2, OfferTier.strong);
    });
  });

  test('puan rakibe göre, yenilgide sıfırın altı yok', () {
    const r = TourRules();
    expect(tourDelta(r, OfferTier.strong, true, 0), 50);
    expect(tourDelta(r, OfferTier.strong, false, 100), -5);
    expect(tourDelta(r, OfferTier.even, true, 0), 30);
    expect(tourDelta(r, OfferTier.even, false, 100), -10);
    expect(tourDelta(r, OfferTier.weak, true, 0), 15);
    expect(tourDelta(r, OfferTier.weak, false, 100), -15);
    expect(tourDelta(r, OfferTier.weak, false, 4), -4);
  });

  test('yenileme bedeli katlanır, 1.000 akçede durur', () {
    const r = TourRules();
    expect([for (var n = 0; n < 6; n++) r.refreshCost(n)], [
      100,
      200,
      400,
      800,
      1000,
      1000,
    ]);
    final d = PlayerData()..akce = 250;
    final ok = handleAction(
      state: d.toJson(),
      action: 'tour_refresh',
      args: {'n': 1, 'rules': <String, Object?>{}},
      now: 0,
      seed: 1,
    );
    expect(ok.error, isNull);
    expect(ok.data.akce, 50);
    final no = handleAction(
      state: ok.data.toJson(),
      action: 'tour_refresh',
      args: {'n': 0, 'rules': <String, Object?>{}},
      now: 0,
      seed: 1,
    );
    expect(no.error, 'not_enough');
  });

  test('kurallar: takım/element kısıtı, katılım koşulu, giriş ücreti', () {
    final d = PlayerData()
      ..granted.addAll(['bozkurt', 'tulpar'])
      ..akce = 500;
    final bozkurt = coreHeroById['bozkurt']!;
    final tulpar = coreHeroById['tulpar']!;
    Map<String, Object?> rules(Map<String, Object?> extra) => {...extra};

    // Takım kısıtı: yalnız Bozkurt'un takımı.
    final teamOnly = rules({
      'teams': [bozkurt.team.name],
    });
    final bad = handleAction(
      state: d.toJson(),
      action: 'tour_side',
      args: {
        'team': ['bozkurt', 'tulpar'],
        'rules': teamOnly,
      },
      now: 0,
      seed: 1,
    );
    expect(
      bad.error,
      bozkurt.team == tulpar.team ? isNull : 'team_rule',
    );

    // Element kısıtı.
    final el = handleAction(
      state: d.toJson(),
      action: 'tour_side',
      args: {
        'team': ['bozkurt'],
        'rules': rules({
          'elements': [
            for (final e in HeroElement.values)
              if (e != bozkurt.element) e.name,
          ],
        }),
      },
      now: 0,
      seed: 1,
    );
    expect(el.error, 'team_rule');

    // Katılım koşulu.
    final lvl = handleAction(
      state: d.toJson(),
      action: 'tour_side',
      args: {
        'team': ['bozkurt'],
        'rules': rules({
          'entry': {'min_kam_level': 99},
        }),
      },
      now: 0,
      seed: 1,
    );
    expect(lvl.error, 'entry_level');

    // Giriş ücreti yalnız ilk katılımda.
    final fee = rules({
      'entry': {'fee_akce': 300},
    });
    final first = handleAction(
      state: d.toJson(),
      action: 'tour_side',
      args: {
        'team': ['bozkurt'],
        'rules': fee,
        'first': true,
      },
      now: 0,
      seed: 1,
    );
    expect(first.error, isNull);
    expect(first.data.akce, 200);
    final again = handleAction(
      state: first.data.toJson(),
      action: 'tour_side',
      args: {
        'team': ['bozkurt'],
        'rules': fee,
      },
      now: 0,
      seed: 1,
    );
    expect(again.data.akce, 200);
  });

  test('kalan canla turnuva: savaş sonunda yalnız can işlenir', () {
    final d = PlayerData()..granted.addAll(['bozkurt', 'tulpar', 'abra']);
    final xpBefore = Map.of(d.xp);
    final akceBefore = d.akce;
    final start = handleAction(
      state: d.toJson(),
      action: 'battle_start',
      args: {
        'kind': 'tournament',
        'team': ['bozkurt', 'tulpar', 'abra'],
        'rules': {'health': 'remaining'},
        'rivalSide': null,
        'meta': {
          'tour': {'event': 'e', 'match': 'm', 'health': 'remaining'},
        },
      },
      now: 0,
      seed: 4,
    );
    expect(start.error, isNull);
    final record = (start.result['record'] as Map).cast<String, Object?>();
    final rec = BattleRecord.fromJson(record);
    final local = Battle.start(rec.setup());
    final log = <Map<String, Object?>>[];
    for (final m in start.result['moves'] as List) {
      final act = decodeAction(
        ((m as Map)['m'] as Map).cast<String, Object?>(),
      );
      local.apply(act);
      log.add(encodeAction(act));
    }
    var state = start.data.toJson();
    Map<String, Object?> last = {};
    final me = Bot(Side.a, seed: 9);
    var guard = 0;
    while (!local.state.isOver && guard++ < 2000) {
      final tried = <String>{};
      BattleAction a;
      while (true) {
        a = guard > 1500 ? Pass(Side.a) : me.next(local, tried);
        final probe = Battle.replay(rec.setup(), [
          for (final m in log) decodeAction(m),
        ]);
        if (probe.apply(a).accepted) break;
      }
      final out = handleAction(
        state: state,
        action: 'battle_move',
        args: {
          'record': record,
          'log': log,
          'action': encodeAction(a),
          'n': log.length + 1,
        },
        now: 1000,
        seed: guard,
      );
      expect(out.error, isNull);
      state = out.data.toJson();
      last = out.result;
      for (final m in out.result['moves'] as List) {
        final act = decodeAction(
          ((m as Map)['m'] as Map).cast<String, Object?>(),
        );
        local.apply(act);
        log.add(encodeAction(act));
      }
    }
    expect(last['over'], isTrue);
    expect(last['hp'], isTrue);
    expect(last['rewards'], isNull);
    final after = PlayerData.fromJson(state);
    expect(after.health.keys.toSet(), {'bozkurt', 'tulpar', 'abra'});
    expect(after.xp, xpBefore);
    expect(after.akce, akceBefore);
  });

  test('bot-bot savaşı sonuna dek oynanır, günlük tekrar oynatılınca aynı', () {
    final d = PlayerData()
      ..granted.addAll(['bozkurt', 'tulpar', 'abra', 'semruk', 'huma']);
    Map<String, Object?> side(List<String> ids) =>
        (handleAction(
                  state: d.toJson(),
                  action: 'pvp_side',
                  args: {'team': ids, 'full': true},
                  now: 0,
                  seed: 1,
                ).result['side']
                as Map)
            .cast<String, Object?>();
    final setup = {
      'v': wireVersion,
      'mode': 'friendly',
      'seed': 77,
      'first': 'b',
      'a': side(['bozkurt', 'tulpar', 'abra']),
      'b': side(['semruk', 'huma']),
    };
    final out = handleAction(
      state: null,
      action: 'battle_auto',
      args: {'setup': setup},
      now: 0,
      seed: 1,
    );
    expect(out.error, isNull);
    expect(out.result['over'], isTrue);
    final moves = out.result['moves'] as List;
    final replay = Battle.replay(
      decodeSetup(setup, heroById: coreHeroOf, tozById: coreTozOf),
      [
        for (final m in moves)
          decodeAction(((m as Map)['m'] as Map).cast<String, Object?>()),
      ],
    );
    expect(replay.state.isOver, isTrue);
    expect(replay.state.outcome?.winner?.name, out.result['winner']);
  });
}
