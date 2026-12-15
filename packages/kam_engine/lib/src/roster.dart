/// Kahraman şablonları. Töz'ler her kahramanın yan hikayesinden doğar;
/// hikayesi yazılmamış kahramanlarda Töz yoktur.
library;

import 'model.dart';

abstract final class Roster {
  /// Bozkurt (Yer, Od, Önder). Kademeler: Börü, Bozkurt, Kök Börü.
  /// Pasif ilk anıdan, Uluma ikinci anıdan, Börü Yüreği üçüncü anıdan doğar.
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
        TozTeamAttackBuff(percent: 0.20, sira: 2),
        TozSelfHeal(percent: 0.20),
      ],
    ),
    toz2: TozDef(
      id: 'boru_yuregi',
      kutCost: 4,
      cooldown: 4,
      target: TozTarget.none,
      effects: [
        TozSelfGuard(reduction: 0.5, reflect: 0.5, enemySira: 2, taunt: true),
      ],
    ),
  );

  static const all = [bozkurt];
}
