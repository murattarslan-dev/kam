import 'package:flutter_test/flutter_test.dart';
import 'package:kam/sandbox/texts.dart';
import 'package:kam_engine/kam_engine.dart';

void main() {
  test('hikaye savaşının sonucunda "senaryo" yazmaz', () {
    for (final side in Side.values) {
      final text = outcomeText(
        BattleOutcome(winner: side, reason: OutcomeReason.scenario),
      );
      expect(text, isNot(contains('(')));
      expect(text.toLowerCase(), isNot(contains('senaryo')));
    }
    expect(sourceName('senaryo'), 'Son Direniş');
  });

  test('öbür sonuçlarda sebep yazılır', () {
    expect(
      outcomeText(
        const BattleOutcome(winner: Side.a, reason: OutcomeReason.fieldCleared),
      ),
      contains('(saha boşaldı)'),
    );
  });
}
