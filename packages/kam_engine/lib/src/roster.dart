/// Kahraman şablonları. Töz'ler her kahramanın yan hikayesinden doğar;
/// hikayesi yazılmamış kahramanlarda Töz yoktur.
library;

import 'model.dart';

abstract final class Roster {
  /// Bozkurt (Yer, Od, Önder). Pasifi Kurt Yoldaşlığı, Töz'leri yan
  /// hikayenin sonraki anılarından gelecek.
  static const bozkurt = HeroDef(
    id: 'bozkurt',
    team: Team.yer,
    element: HeroElement.od,
    role: Role.onder,
    baseStats: Stats(hp: 1100, attack: 105, defense: 35),
    passive: PassiveDef(
      id: 'kurtYoldasligi',
      kind: PassiveKind.allyAttackAura,
      threshold: 0.30,
      valuesByTier: [
        [0.10, 0.25],
        [0.15, 0.30],
        [0.20, 0.40],
      ],
    ),
  );

  static const all = [bozkurt];
}
