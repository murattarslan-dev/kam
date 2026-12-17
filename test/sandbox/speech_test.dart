import 'package:flutter_test/flutter_test.dart';
import 'package:kam/sandbox/arena/speech.dart';
import 'package:kam_engine/kam_engine.dart';

void main() {
  Battle start() => Battle.start(
    BattleSetup(
      mode: BattleMode.story,
      seed: 1,
      firstSide: Side.a,
      a: const SideSetup(
        field: [
          UnitSetup(def: Roster.bozkurt),
          UnitSetup(def: Roster.tepegoz),
        ],
      ),
      b: const SideSetup(field: [UnitSetup(def: Roster.tepegoz)]),
    ),
  );

  test('karşılaşma sözü ilk saldırıda bir kez, ölüm sözü öncelikli', () {
    final b = start();
    final d = SpeechDirector();
    final hit = DamageDealt(
      sourceId: 'a1',
      targetId: 'b0',
      amount: 10,
      crit: false,
      miss: false,
    );
    // Tepegöz'ün Tepegöz'e sözü yok: konuşmaz.
    expect(d.onEvents(b.state, [hit], now: 0, languageCode: 'tr'), isFalse);
    final died = UnitDied('b0');
    expect(d.onEvents(b.state, [died], now: 1, languageCode: 'tr'), isTrue);
    expect(d.current!.text, 'Gözüm... yine gözüm...');
    expect(d.current!.unitId, 'b0');
    // Balon dururken başka söz çıkmaz.
    final crit = DamageDealt(
      sourceId: 'a0',
      targetId: 'b0',
      amount: 10,
      crit: true,
      miss: false,
    );
    expect(d.onEvents(b.state, [crit], now: 1.5, languageCode: 'tr'), isFalse);
    expect(
      d.onEvents(
        b.state,
        [crit],
        now: 1 + SpeechDirector.duration,
        languageCode: 'en',
      ),
      isTrue,
    );
    expect(d.current!.unitId, 'a0');
    // Aynı kahraman 3 sıra dolmadan yeniden konuşmaz.
    expect(d.onEvents(b.state, [crit], now: 10, languageCode: 'tr'), isFalse);
  });
}
