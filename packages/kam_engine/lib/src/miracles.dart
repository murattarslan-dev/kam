/// Tengrilerin 9 mucizesi. Davranışları motorda (engine.dart) çözülür,
/// sayıları burada durur.
library;

enum Tengri { erlik, ulgen, kayra }

enum MiracleId {
  // Erlik: kara büyü, her mucize bir bedel ister.
  kargasa,
  olumCagrisi,
  kanBedeli,
  // Ülgen: ak büyü, bedelsiz, uzun şarj.
  akSu,
  akOrtu,
  yazgiBukumu,
  // Kayra: engel ve panzehir.
  toprakMuhru,
  susturanToprak,
  kokBagi,
}

enum MiracleTarget { none, enemyUnit, ownUnit }

class MiracleDef {
  const MiracleDef({
    required this.id,
    required this.tengri,
    required this.kutCost,
    required this.chargeRounds,
    required this.target,
  });

  final MiracleId id;
  final Tengri tengri;
  final int kutCost;

  /// Savaşlar arası taşınan şarj süresi, tur cinsinden.
  final int chargeRounds;
  final MiracleTarget target;
}

const Map<MiracleId, MiracleDef> miracleDefs = {
  MiracleId.kargasa: MiracleDef(
    id: MiracleId.kargasa,
    tengri: Tengri.erlik,
    kutCost: 12,
    chargeRounds: 40,
    target: MiracleTarget.none,
  ),
  MiracleId.olumCagrisi: MiracleDef(
    id: MiracleId.olumCagrisi,
    tengri: Tengri.erlik,
    kutCost: 11,
    chargeRounds: 30,
    target: MiracleTarget.none,
  ),
  MiracleId.kanBedeli: MiracleDef(
    id: MiracleId.kanBedeli,
    tengri: Tengri.erlik,
    kutCost: 10,
    chargeRounds: 25,
    target: MiracleTarget.ownUnit,
  ),
  MiracleId.akSu: MiracleDef(
    id: MiracleId.akSu,
    tengri: Tengri.ulgen,
    kutCost: 10,
    chargeRounds: 45,
    target: MiracleTarget.none,
  ),
  MiracleId.akOrtu: MiracleDef(
    id: MiracleId.akOrtu,
    tengri: Tengri.ulgen,
    kutCost: 10,
    chargeRounds: 50,
    target: MiracleTarget.none,
  ),
  MiracleId.yazgiBukumu: MiracleDef(
    id: MiracleId.yazgiBukumu,
    tengri: Tengri.ulgen,
    kutCost: 12,
    chargeRounds: 80,
    target: MiracleTarget.none,
  ),
  MiracleId.toprakMuhru: MiracleDef(
    id: MiracleId.toprakMuhru,
    tengri: Tengri.kayra,
    kutCost: 11,
    chargeRounds: 50,
    target: MiracleTarget.none,
  ),
  MiracleId.susturanToprak: MiracleDef(
    id: MiracleId.susturanToprak,
    tengri: Tengri.kayra,
    kutCost: 10,
    chargeRounds: 45,
    target: MiracleTarget.none,
  ),
  MiracleId.kokBagi: MiracleDef(
    id: MiracleId.kokBagi,
    tengri: Tengri.kayra,
    kutCost: 10,
    chargeRounds: 40,
    target: MiracleTarget.enemyUnit,
  ),
};

/// Mucize sayıları.
abstract final class MiracleRules {
  static const olumCagrisiThreshold = 0.25;
  static const olumCagrisiCostPerKill = 0.10;
  static const kanBedeliAttackShare = 0.5;
  static const akSuHeal = 0.35;
  static const akOrtuReduction = 0.40;
  static const akOrtuSira = 3;
  static const yazgiBukumuRounds = 3;
  static const toprakMuhruRounds = 5;
  static const susturanToprakRounds = 3;
  static const kokBagiRounds = 3;
}
