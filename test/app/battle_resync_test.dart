import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/pvp/pvp_link.dart';
import 'package:kam/app/server/battle_room.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam/sandbox/status_info.dart';
import 'package:kam_engine/kam_engine.dart';

/// Savaş sırasında bağlantı değişince (mobil veri → Wi-Fi) hamlenin cevabı
/// yolda kaybolur; savaş sunucudaki günlükten kaldığı yerden sürmeli
/// (Murat 23 Ara: 1.3 savaşı 12. turda başa sardı, ilerlemedi).
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
  });

  test('veritabanı sıralamaları yönünü açıkça yazar', () {
    // supabase order() yön verilmezse büyükten küçüğe sıralar; savaş
    // günlüğü bu yüzden sondan başa okunmuştu.
    final bare = RegExp(r"\.order\(\s*[^,()]+,?\s*\)");
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      expect(bare.hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
    }
  });

  for (final arrived in [true, false]) {
    testWidgets(
      arrived
          ? 'cevabı kaybolan hamleden sonra savaş kaldığı yerden sürer'
          : 'sunucuya ulaşmayan hamle yeniden gönderilir',
      (tester) => _lostMove(tester, arrived: arrived),
    );
  }

  testWidgets('PvP: sunucudan ayrışan ekran günlükten yeniden kurulur', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SeenStatuses.debugSet({});
    addTearDown(() => SeenStatuses.debugSet(null));
    await GameServer.instance.debugUseLocal();
    final setup = BattleSetup(
      mode: BattleMode.practice,
      seed: 7,
      firstSide: Side.a,
      a: const SideSetup(
        field: [UnitSetup(def: Roster.dagHani)],
        bench: [],
        miracles: {},
      ),
      b: const SideSetup(
        field: [UnitSetup(def: Roster.tulpar)],
        bench: [],
        miracles: {},
      ),
    );
    final server = Battle.start(setup);
    final link = _FakeLink();
    void play(BattleAction a) {
      expect(server.apply(a).accepted, isTrue);
      link.log.add((a, server.state.hash));
    }

    play(Pass(Side.a));
    play(Pass(Side.b));
    link.history = List.of(link.log);
    await tester.pumpWidget(
      MaterialApp(
        home: BattleScreen(setup: setup, vsBot: false, pvp: link),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    // Yarım kalan maça dönüldü: günlükteki yerden sürer.
    expect(link.reads, 0);
    await tester.tap(find.text('SIRAYI BİTİR'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    expect(link.sent, [3]);

    // Hamle kabul edilmedi, bu arada süre doldu ve rakip oynadı.
    play(SiraTimeout(Side.a));
    play(Pass(Side.b));
    link.offline = 1;
    link.rejected!();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 2));
    expect(link.reads, 2);
    // Sıra yine bizde: sonraki hamle günlüğün devamı.
    await tester.tap(find.text('SIRAYI BİTİR'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    expect(link.sent, [3, 5]);
    expect(find.text('Bağlantı bozuldu'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  });
}

Future<void> _lostMove(WidgetTester tester, {required bool arrived}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SeenStatuses.debugSet({});
  addTearDown(() => SeenStatuses.debugSet(null));
  final backend = _LostReplyBackend(arrived: arrived);
  await GameServer.instance.attach(backend);
  BattleRoom? room;
  BattleRoom.start({
    'kind': 'story',
    'story': 'b1_kambar',
  }).then((r) => room = r);
  await tester.pump();
  await tester.pumpWidget(
    MaterialApp(
      home: BattleScreen(
        setup: room!.setup,
        room: room,
        vsBot: true,
        practice: true,
        story: true,
      ),
    ),
  );
  final log = backend.battles[room!.id]!.log;
  int passes() => log.where((m) => m['s'] == 'a' && m['t'] == 'pass').length;

  // Sırayı bırakır, botun cevabı oynanana dek bekler.
  Future<void> pass() async {
    final before = passes();
    for (var i = 0; i < 60 && passes() == before; i++) {
      final b = find.text('SIRAYI BİTİR');
      if (b.evaluate().isNotEmpty) {
        await tester.tap(b, warnIfMissed: false);
      }
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(passes(), before + 1);
  }

  await pass();
  await pass();
  backend.loseNext = true;
  await pass();
  expect(backend.loseNext, isFalse);
  // Yeniden kurulan savaşta sıra yine oyuncuda, hamleler kabul ediliyor.
  await pass();
  await pass();
  // Ulaşmış hamlenin tekrarı bir kez reddedilir, başkası değil.
  expect(backend.errors, arrived ? ['move_no'] : isEmpty);
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 13));
}

/// Sunucusu elle sürülen PvP bağlantısı.
class _FakeLink implements PvpLink {
  final log = <(BattleAction, int)>[];
  final sent = <int>[];
  void Function()? rejected;
  int offline = 0;
  int reads = 0;

  @override
  List<(BattleAction, int)> history = const [];

  @override
  Side get me => Side.a;

  @override
  String get rivalName => 'Rakip';

  @override
  bool get rewards => false;

  @override
  Future<List<(BattleAction, int)>?> fetchLog() async {
    reads++;
    return offline-- > 0 ? null : List.of(log);
  }

  @override
  set onRejected(void Function() callback) => rejected = callback;

  @override
  set waitingForRival(bool value) {}

  @override
  void listen(void Function(BattleAction, int, int) onMove) {}

  @override
  void send(BattleAction action, int moveNo, int hash) => sent.add(moveNo);

  @override
  Future<int?> finish(Side? winner, int hash, int moves) async => null;

  @override
  void close() {}
}

/// Bir hamlede bağlantı kopar: hamle ya hiç ulaşmaz ya da işlenir ama
/// cevabı kaybolur.
class _LostReplyBackend extends LocalGameBackend {
  _LostReplyBackend({required this.arrived});

  final bool arrived;
  bool loseNext = false;
  final errors = <Object>[];

  @override
  Future<Map<String, Object?>> send(
    String action,
    Map<String, Object?> args,
  ) async {
    if (action != 'battle_move') return super.send(action, args);
    final lose = loseNext;
    loseNext = false;
    if (lose && !arrived) throw const SocketException('bağlantı yok');
    final r = await super.send(action, args);
    if (r['error'] case final e?) errors.add(e);
    if (lose) throw const SocketException('bağlantı değişti');
    return r;
  }
}
