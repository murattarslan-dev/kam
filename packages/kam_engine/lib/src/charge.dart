/// Mucize şarjının savaşlar arası hesabı. Sonuç oyuncu hesabında saklanır.
library;

import 'miracles.dart';
import 'state.dart';

/// Bir savaştan sonra mucizelerin kalan şarj turları.
///
/// [before]: savaş öncesi kalan turlar (0 = dolu). [used]: bu savaşta
/// kullanılanlar ve kullanıldıkları tur. [roundsPlayed]: tamamlanan tur.
/// Dostluk ve turnuvada şarj değişmez.
Map<MiracleId, int> chargeAfterBattle({
  required BattleMode mode,
  required Map<MiracleId, int> before,
  required Map<MiracleId, int> used,
  required int roundsPlayed,
}) {
  if (!mode.usesCharge) return Map.of(before);
  final after = <MiracleId, int>{};
  for (final id in {...before.keys, ...used.keys}) {
    final usedRound = used[id];
    if (usedRound != null) {
      final elapsed = (roundsPlayed - usedRound).clamp(0, 1 << 30);
      after[id] = (miracleDefs[id]!.chargeRounds - elapsed).clamp(0, 1 << 30);
    } else {
      after[id] = ((before[id] ?? 0) - roundsPlayed).clamp(0, 1 << 30);
    }
  }
  return after;
}
