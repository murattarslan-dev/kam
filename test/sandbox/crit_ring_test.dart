import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/arena/arena_view.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam/sandbox/crit_ring.dart';
import 'package:kam/sandbox/status_info.dart';
import 'package:kam_engine/kam_engine.dart';

/// Kritik gelince saldırı hemen inmez: zamanlama halkası açılır (Murat
/// 30 Ara).
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
  });

  test('halka en genişte 1,5, en darda 2,5 verir ve geri açılır', () {
    int at(int ms) => CritRingTiming.percent(
      CritRingTiming.tightness(Duration(milliseconds: ms)),
    );
    expect(
      [at(0), at(350), at(700), at(1050), at(1400)],
      [150, 200, 250, 200, 150],
    );
  });

  BattleSetup setup(int seed) => BattleSetup(
    mode: BattleMode.practice,
    seed: seed,
    firstSide: Side.a,
    a: const SideSetup(field: [UnitSetup(def: Roster.tulpar)]),
    b: const SideSetup(field: [UnitSetup(def: Roster.dagHani)]),
  );
  const hit = Attack(Side.a, attackerId: 'a0', targetId: 'b0');
  int seedWhere(bool crit) {
    for (var s = 1; ; s++) {
      final b = Battle.start(setup(s));
      final target = b.critTargetOf(hit);
      final d = b.apply(hit).events.whereType<DamageDealt>().first;
      if ((target != null) == crit && !d.miss) return s;
    }
  }

  int hpAfter(int seed, int? percent) {
    final b = Battle.start(setup(seed));
    b.apply(percent == null ? hit : withCritPercent(hit, percent));
    return b.state.unitById('b0')!.hp;
  }

  Future<BattleState> attack(WidgetTester tester, int seed, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SeenStatuses.debugSet({});
    addTearDown(() => SeenStatuses.debugSet(null));
    await GameServer.instance.debugUseLocal();
    await tester.pumpWidget(
      MaterialApp(
        home: BattleScreen(
          key: ValueKey(seed),
          setup: setup(seed),
          vsBot: false,
          practice: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    ArenaView arena() => tester.widget<ArenaView>(find.byType(ArenaView));
    arena().onTap('a0');
    await tester.pump();
    arena().onTap('b0');
    await tester.pump();
    await tester.tap(find.text('SALDIR'));
    await tester.pump();
    return arena().battle.state;
  }

  Future<void> end(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  }

  for (final size in const [Size(320, 568), Size(390, 844), Size(1280, 800)]) {
    testWidgets('kritik halkada bekler, dokununca çarpanla iner $size', (
      tester,
    ) async {
      final seed = seedWhere(true);
      final s = await attack(tester, seed, size);
      final full = s.unitById('b0')!.hp;
      expect(find.byType(CritRing), findsOneWidget);
      // Çift dokunuş payı: ilk anlarda sayılmaz.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(size.center(Offset.zero));
      await tester.pump(const Duration(milliseconds: 600));
      expect(s.unitById('b0')!.hp, full);
      await tester.tapAt(const Offset(20, 20));
      await tester.pump();
      expect(s.unitById('b0')!.hp, full);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.byType(CritRing), findsNothing);
      expect(s.unitById('b0')!.hp, hpAfter(seed, 250));
      await end(tester);
    });
  }

  testWidgets('hiç dokunulmazsa 1,5 ile iner', (tester) async {
    final seed = seedWhere(true);
    final s = await attack(tester, seed, const Size(390, 844));
    await tester.pump(CritRingTiming.total + const Duration(milliseconds: 50));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.byType(CritRing), findsNothing);
    expect(s.unitById('b0')!.hp, hpAfter(seed, 150));
    await end(tester);
  });

  testWidgets('kritik değilse halka açılmaz, vuruş hemen iner', (tester) async {
    final seed = seedWhere(false);
    final s = await attack(tester, seed, const Size(390, 844));
    expect(find.byType(CritRing), findsNothing);
    expect(s.unitById('b0')!.hp, hpAfter(seed, null));
    await end(tester);
  });
}
