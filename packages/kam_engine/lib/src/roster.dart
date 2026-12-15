/// Kahraman şablonları. Töz'ler her kahramanın yan hikayesinden doğar;
/// hikayesi yazılmamış kahramanlarda Töz yoktur.
library;

import 'model.dart';

abstract final class Roster {
  /// Bozkurt (Yer, Od, Önder). Kademeler: Börü, Bozkurt, Kök Börü.
  /// Pasif ilk anıdan, Uluma ikinci anıdan doğar; Töz 2 üçüncü anıyı bekliyor.
  static const bozkurt = HeroDef(
    id: 'bozkurt',
    team: Team.yer,
    element: HeroElement.od,
    role: Role.onder,
    baseStats: Stats(hp: 1100, attack: 105, defense: 35),
    passive: PassiveDef(
      id: 'disineKanDegen',
      kind: PassiveKind.extraAttackOnKill,
      valuesByTier: [
        [0.0, 0],
        [0.20, 0],
        [0.20, 1],
      ],
    ),
    toz1: TozDef(
      id: 'uluma',
      kutCost: 3,
      cooldown: 3,
      target: TozTarget.none,
      effects: [
        TozTeamAttackBuff(
          percent: 0.20,
          sira: 2,
          lowHpPercent: 0.40,
          lowHpThreshold: 0.30,
        ),
      ],
    ),
  );

  static const all = [bozkurt];
}
