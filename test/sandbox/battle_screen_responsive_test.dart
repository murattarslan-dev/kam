import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/app/widgets/parchment.dart';
import 'package:kam/sandbox/battle_cue_layer.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam/sandbox/battle_tactics.dart';
import 'package:kam/sandbox/setup_screen.dart';
import 'package:kam/sandbox/status_info.dart';
import 'package:kam/sandbox/heroes.dart';
import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';

/// Savaş ekranı telefonlarda, katlanabilirlerde (kapalı/açık) ve
/// tabletlerde taşmadan açılır; kart görünümü ve hedef şeridi de sığar.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
  });

  const sizes = {
    'küçük telefon': Size(320, 568),
    'telefon': Size(390, 844),
    'Fold dış ekran': Size(344, 882),
    'Fold açık dikey': Size(690, 829),
    'Fold açık yatay': Size(829, 690),
    'Flip': Size(412, 1006),
    'tablet dikey': Size(800, 1280),
    'tablet yatay': Size(1280, 800),
  };

  BattleSetup setup({Set<MiracleId>? miracles}) {
    SideSetup side(List<String> ids) => SideSetup(
      field: [
        for (final id in ids.take(3))
          UnitSetup(def: currentDef(id), ownedTier: 2),
      ],
      bench: [
        for (final id in ids.skip(3))
          UnitSetup(def: currentDef(id), ownedTier: 2),
      ],
      miracles: miracles ?? MiracleId.values.toSet(),
    );
    return BattleSetup(
      mode: BattleMode.friendly,
      seed: 7,
      firstSide: Side.a,
      a: side(['bozkurt', 'tulpar', 'semruk', 'huma', 'merkut']),
      b: side(['alKarisi', 'tepegoz', 'sahmeran', 'yelbegen', 'abra']),
    );
  }

  for (final e in sizes.entries) {
    testWidgets('savaş ekranı ${e.key} ${e.value}', (tester) async {
      tester.view.physicalSize = e.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: BattleScreen(setup: setup(), vsBot: false)),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('KART'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.textContaining('TULPAR').first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.textContaining('AL KARISI').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('SALDIR'), findsOneWidget);
      await tester.tap(find.text('ARENA'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      // Ekrandan çıkarken açık zamanlayıcı kalmasın.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }

  testWidgets('hazırlık maçında menü yok; çekil ve günlük üst şeritte', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: BattleScreen(setup: setup(), vsBot: true, practice: true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('KART'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.longPress(find.textContaining('TULPAR').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Düzenle'), findsNothing);
    // Menü yok: çekilme ve günlük üst şeritte, test araçları gizli.
    expect(find.byTooltip('Savaştan çekil'), findsOneWidget);
    expect(find.byTooltip('Günlük'), findsOneWidget);
    expect(find.byTooltip('Test araçları'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('yeni etki ilk kez çıkınca ipucu, dokununca açıklama, sözlük', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SeenStatuses.debugSet({});
    addTearDown(() => SeenStatuses.debugSet(null));
    await tester.pumpWidget(
      MaterialApp(
        home: BattleScreen(setup: setup(), vsBot: true, practice: true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('KART'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.textContaining('BOZKURT').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Evrim: II'));
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('Uluma'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('YENİ ETKİ · '), findsOneWidget);
    // Aynı etki ikinci kez ipucu vermez.
    expect(SeenStatuses.markSeen(StatusKind.attackBuff), isFalse);
    await tester.tap(
      find
          .descendant(
            of: find.byType(HeroBadges),
            matching: find.byIcon(statusIcon(StatusKind.attackBuff)),
          )
          .first,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('kalan'), findsOneWidget);
    expect(find.text('Saldırısı artar.'), findsWidgets);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('Günlük'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('İŞARETLER'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('İYİ ETKİLER'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('mucize parşömeni kapanır; Kut yetmeyen mucize seçilemez', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: BattleScreen(setup: setup(), vsBot: false)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    Future<void> open() async {
      await tester.tap(
        find
            .byWidgetPredicate(
              (w) => w is Semantics && w.properties.label == 'Mucize',
            )
            .first,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('MUCİZELER'), findsOneWidget);
    }

    // Kapat düğmesi.
    await open();
    await tester.tap(find.byType(ParchmentCloseButton));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('MUCİZELER'), findsNothing);

    // Parşömenin dışına dokunmak.
    await open();
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('MUCİZELER'), findsNothing);

    // 1. tur: Kargaşa 15. tur bitmeden açılmaz, seçilemez, parşömen açık
    // kalır.
    await open();
    await tester.tap(find.textContaining('Kargaşa').first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('MUCİZELER'), findsOneWidget);
    expect(find.textContaining('16. turda açılır'), findsWidgets);
    expect(find.textContaining('6. turda açılır'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  for (final e in sizes.entries) {
    testWidgets('savaş hazırlığı ${e.key} ${e.value}', (tester) async {
      tester.view.physicalSize = e.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      GameServer.instance.debugSetData(
        PlayerData.fromJson({
          'unlocked': [for (final h in sandboxHeroes) h.def.id],
        }),
      );
      addTearDown(() => GameServer.instance.debugSetData(PlayerData()));
      await tester.pumpWidget(
        const MaterialApp(home: SetupScreen(practice: true)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      for (final name in ['BOZKURT', 'TEPEGÖZ', 'DAĞ HANI']) {
        final f = find.textContaining(name);
        if (f.evaluate().isEmpty) continue;
        await tester.tap(f.first, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.text('SEN'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('RAKİP'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  Finder miracleButton() => find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.label == 'Mucize',
  );

  testWidgets('hiç mucize açılmamışsa mucize düğmesi yok', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: BattleScreen(setup: setup(miracles: {}), vsBot: false),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(miracleButton(), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('yalnız açılmış mucizeler listelenir', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final erlik = {
      for (final d in miracleDefs.values)
        if (d.tengri == Tengri.erlik) d.id,
    };
    await tester.pumpWidget(
      MaterialApp(
        home: BattleScreen(setup: setup(miracles: erlik), vsBot: false),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(miracleButton().first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('MUCİZELER'), findsOneWidget);
    expect(find.textContaining('Kargaşa'), findsWidgets);
    expect(find.textContaining('Ak Su'), findsNothing);
    expect(find.textContaining('Kök Bağı'), findsNothing);
    expect(find.text('ÜLGEN'), findsNothing);
    expect(find.text('KAYRA'), findsNothing);
  });

  group('Kut hamleleri ve ağır darbe', () {
    BattleSetup tactics() {
      final s = setup(miracles: {});
      UnitSetup low(UnitSetup u) => UnitSetup(def: u.def, ownedTier: 1);
      return BattleSetup(
        mode: s.mode,
        seed: s.seed,
        firstSide: s.firstSide,
        tactics: true,
        heavySide: Side.b,
        a: SideSetup(
          field: [for (final u in s.a.field) low(u)],
          bench: [for (final u in s.a.bench) low(u)],
          miracles: const {},
        ),
        b: s.b,
      );
    }

    for (final e in sizes.entries) {
      testWidgets('ekran ${e.key} ${e.value}', (tester) async {
        SeenStatuses.debugSet(null);
        tester.view.physicalSize = e.value;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(home: BattleScreen(setup: tactics(), vsBot: false)),
        );
        await tester.pump(const Duration(milliseconds: 500));
        // Töz'ü olmayan takımda boş Töz satırı yerine iki hamle durur.
        expect(find.text('Güçlü vuruş'), findsOneWidget);
        expect(find.text('Siper'), findsOneWidget);
        expect(find.text('Töz 1'), findsNothing);
        // İkinci turda rakip ağır darbe hazırlar, uyarı görünür.
        expect(find.byType(HeavyBar), findsNothing);
        // İpuçları her ekranda kapatılabilir.
        Future<void> closeTips() async {
          for (var i = 0; i < 6; i++) {
            if (find.text('TAMAM').evaluate().isEmpty) return;
            await tester.tap(find.text('TAMAM').first);
            await tester.pump(const Duration(milliseconds: 300));
          }
          expect(find.text('TAMAM'), findsNothing);
        }

        Future<void> endTurn() async {
          await tester.tap(find.text('SIRAYI BİTİR'));
          for (var i = 0; i < 20; i++) {
            await tester.pump(const Duration(milliseconds: 200));
          }
        }

        await closeTips();
        await endTurn();
        await endTurn();
        expect(find.byType(HeavyBar), findsOneWidget);
        expect(find.textContaining('Ağır darbe:'), findsOneWidget);
        // Güçlü vuruş: aç, hedef seç, düğme değişir.
        await closeTips();
        await tester.tap(find.text('KART'));
        await tester.pump(const Duration(milliseconds: 300));
        await closeTips();
        await tester.tap(find.textContaining('TULPAR').first);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Güçlü vuruş'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.textContaining('AL KARISI').first);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Güçlü vuruş açık'), findsOneWidget);
        expect(find.text('GÜÇLÜ VUR'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      });
    }

    testWidgets('Kut hamlesi olmayan savaşta düğmeler yok', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: BattleScreen(setup: setup(), vsBot: false)),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Siper'), findsNothing);
      expect(find.text('Töz 1').evaluate().length, lessThanOrEqualTo(1));
    });
  });
}
