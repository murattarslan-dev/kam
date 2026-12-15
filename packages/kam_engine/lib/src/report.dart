/// Savaş sonu özeti: kalıcı kayda geçenler.
library;

import 'miracles.dart';
import 'state.dart';

class UnitExit {
  const UnitExit({
    required this.unitId,
    required this.heroId,
    required this.hpRatio,
  });

  final String unitId;
  final String heroId;

  /// Savaştan çıkış canı, en yüksek cana oranla. Ölen 0; Kan Bedeli kurbanı
  /// 1 canla çıkar; kenara çekilen o anki canıyla.
  final double hpRatio;
}

class BattleReport {
  const BattleReport({
    required this.outcome,
    required this.roundsPlayed,
    required this.exits,
    required this.miraclesUsed,
  });

  final BattleOutcome outcome;

  /// Savaşın bittiği tur (şarj hesabında oynanan tur sayısı olarak
  /// kullanılır).
  final int roundsPlayed;
  final Map<Side, List<UnitExit>> exits;
  final Map<Side, Map<MiracleId, int>> miraclesUsed;

  factory BattleReport.from(BattleState state) {
    if (state.outcome == null) {
      throw StateError('Savaş bitmeden rapor çıkarılamaz');
    }
    return BattleReport(
      outcome: state.outcome!,
      roundsPlayed: state.round,
      exits: {
        for (final s in Side.values)
          s: [
            for (final u in state.sideOf(s).units)
              UnitExit(
                unitId: u.id,
                heroId: u.def.id,
                hpRatio: u.sacrificed
                    ? 1 / u.maxHp
                    : (u.isAlive ? u.hpRatio : 0),
              ),
          ],
      },
      miraclesUsed: {
        for (final s in Side.values)
          s: {
            for (final e in state.sideOf(s).usedMiracles.entries)
              e.key: e.value,
          },
      },
    );
  }
}
