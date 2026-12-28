import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/analytics/play_log.dart';

/// Ekran ve bölüm süreleri: yalnız ekrandayken sayılır, hesap ve oturum
/// değişince karışmaz.
void main() {
  final log = PlayLog.instance;
  var now = 0;
  void pass(int seconds) => now += seconds * 1000;

  setUp(() {
    now = 0;
    log.debugClock = () => now;
    log.debugReset();
  });
  tearDown(() => log.debugClock = null);

  Route<void> route(String name) => MaterialPageRoute<void>(
    settings: Seen(name),
    builder: (_) => const SizedBox(),
  );

  test('ilk oturum açılıştan başlar', () {
    // debugReset çağrılmamış, taze kayıt.
    final p = PlayLog.fresh(() => now);
    pass(3);
    p.didPush(route('hikaye'), null);
    pass(4);
    expect(p.payload()['age'], 7);
    expect(p.payload()['active'], 7);
  });

  test('ekranlar sırayla, süreleriyle; adsız pencere alttakine sayılır', () {
    final home = route('hikaye'), shop = route('pazar');
    log.didPush(home, null);
    pass(10);
    log.didPush(shop, home);
    pass(2);
    final box = MaterialPageRoute<void>(builder: (_) => const SizedBox());
    log.didPush(box, shop);
    pass(3);
    log.didPop(box, shop);
    log.didPop(shop, home);
    expect(log.path, ['hikaye:10', 'pazar:5']);
    pass(4);
    log.didReplace(newRoute: route('profil'), oldRoute: home);
    expect(log.path.last, 'hikaye:4');
  });

  test('arka planda geçen süre sayılmaz; 30 dakikadan sonra yeni oturum', () {
    log.didPush(route('hikaye'), null);
    log.chapterStart('b1_1', replay: false);
    pass(5);
    log.hide();
    pass(600);
    log.show();
    pass(5);
    expect(log.path, ['hikaye:5!']);
    expect(log.payload()['active'], 10);
    expect(log.chapter!.readMs, 10000);
    final first = log.payload()['session'];

    log.hide();
    pass(31 * 60);
    log.show();
    pass(1);
    final p = log.payload();
    expect(p['session'], isNot(first));
    expect(p['active'], 1);
    expect(p['path'], isEmpty);
    // Açık bölüm sürer.
    expect(log.chapter!.readMs, 11000);
  });

  test('bölüm: okuma ve savaş ayrı, atlanan sahne ve son yer', () {
    final story = route(PlayLog.story), battle = route(PlayLog.battle);
    log.didPush(story, null);
    final play = log.chapterStart('p1', replay: false);
    pass(20);
    log.chapterSkip(1);
    log.chapterAt(2, 3);
    log.didPush(battle, story);
    log.tutorialAt(4);
    pass(60);
    log.didPop(battle, story);
    pass(10);
    log.chapterEnd(play, finished: true);
    pass(30);
    expect(log.chapter, isNull);
    final c = (log.payload()['chapters']! as List).single as Map;
    expect(c['read'], 30);
    expect(c['battle'], 60);
    expect(c['skipped'], [1]);
    expect((c['scene'], c['line'], c['tutorial']), (2, 3, 4));
    expect(c['outcome'], 'bitti');
  });

  testWidgets('sekme, kendi ekranının adını değiştirir', (t) async {
    late BuildContext inner;
    await t.pumpWidget(
      MaterialApp(
        navigatorObservers: [log],
        home: Builder(
          builder: (c) {
            inner = c;
            return const SizedBox();
          },
        ),
      ),
    );
    pass(1);
    log.tab(inner, 'kahramanlar');
    pass(2);
    log.tab(inner, 'pazar');
    expect(log.path, ['acilis:1', 'kahramanlar:2']);
  });
}
