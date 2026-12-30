/// PvP için kurulum ve hamlelerin JSON biçimi.
///
/// Lockstep: maç başında kurulum bir kez yazılır, sonra her cihaz yalnız
/// kendi hamlesini gönderir; iki cihaz da aynı motoru çalıştırır ve
/// [BattleState.hash] ile aynı hâlde olduklarını doğrular. Kahraman ve takılı
/// Töz tanımları kimlikle gönderilir, karşı cihaz kendi verisinden çözer.
library;

import 'actions.dart';
import 'miracles.dart';
import 'model.dart';
import 'rules.dart';
import 'setup.dart';
import 'state.dart';

typedef WireJson = Map<String, Object?>;

/// Biçim değişirse artar; farklı sürümdeki iki cihaz eşleşmemeli.
const int wireVersion = 1;

class WireFormatException implements Exception {
  WireFormatException(this.message);

  final String message;

  @override
  String toString() => 'WireFormatException: $message';
}

// ---------------------------------------------------------------- hamleler

WireJson encodeAction(BattleAction a) => switch (a) {
  Attack() => {
    't': 'attack',
    's': a.side.name,
    'u': a.attackerId,
    'x': a.targetId,
    if (a.power) 'p': true,
    if (a.critPercent != null) 'c': a.critPercent,
  },
  Guard() => {'t': 'guard', 's': a.side.name, 'u': a.unitId},
  UseToz() => {
    't': 'toz',
    's': a.side.name,
    'u': a.unitId,
    'i': a.index,
    if (a.targetId != null) 'x': a.targetId,
    if (a.critPercent != null) 'c': a.critPercent,
  },
  Evolve() => {'t': 'evolve', 's': a.side.name, 'u': a.unitId},
  Swap() => {
    't': 'swap',
    's': a.side.name,
    'u': a.fieldUnitId,
    'b': a.benchUnitId,
  },
  Deploy() => {
    't': 'deploy',
    's': a.side.name,
    'b': a.benchUnitId,
    'slot': a.slot,
  },
  Withdraw() => {'t': 'withdraw', 's': a.side.name, 'u': a.unitId},
  CastMiracle() => {
    't': 'miracle',
    's': a.side.name,
    'm': a.miracle.name,
    if (a.targetId != null) 'x': a.targetId,
  },
  Pass() => {'t': 'pass', 's': a.side.name},
  SiraTimeout() => {'t': 'timeout', 's': a.side.name},
  Retreat() => {'t': 'retreat', 's': a.side.name},
  RetreatAnswer() => {'t': 'retreatAnswer', 's': a.side.name, 'ok': a.allow},
};

BattleAction decodeAction(WireJson j) {
  final side = _side(j['s']);
  String str(String k) => _req<String>(j, k);
  final t = j['t'];
  return switch (t) {
    'attack' => Attack(
      side,
      attackerId: str('u'),
      targetId: str('x'),
      power: j['p'] == true,
      critPercent: _critPercent(j['c']),
    ),
    'guard' => Guard(side, unitId: str('u')),
    'toz' => UseToz(
      side,
      unitId: str('u'),
      index: _req<num>(j, 'i').toInt(),
      targetId: j['x'] as String?,
      critPercent: _critPercent(j['c']),
    ),
    'evolve' => Evolve(side, unitId: str('u')),
    'swap' => Swap(side, fieldUnitId: str('u'), benchUnitId: str('b')),
    'deploy' => Deploy(
      side,
      benchUnitId: str('b'),
      slot: _req<num>(j, 'slot').toInt(),
    ),
    'withdraw' => Withdraw(side, unitId: str('u')),
    'miracle' => CastMiracle(
      side,
      miracle: _enum(MiracleId.values, str('m')),
      targetId: j['x'] as String?,
    ),
    'pass' => Pass(side),
    'timeout' => SiraTimeout(side),
    'retreat' => Retreat(side),
    'retreatAnswer' => RetreatAnswer(side, allow: _req<bool>(j, 'ok')),
    _ => throw WireFormatException('Bilinmeyen hamle: $t'),
  };
}

/// Halka çarpanı istemciden gelir: sınır dışı değer hamleyi geçersiz kılar.
int? _critPercent(Object? v) {
  if (v == null) return null;
  if (v is! num ||
      v != v.roundToDouble() ||
      v < Rules.critRingMin ||
      v > Rules.critRingMax) {
    throw WireFormatException('Geçersiz kritik çarpanı: $v');
  }
  return v.toInt();
}

// ----------------------------------------------------------------- kurulum

/// Kurulumu JSON'a çevirir. Senaryolu olaylar (yalnız hikayede) gönderilmez.
WireJson encodeSetup(BattleSetup s) {
  if (s.scenario.isNotEmpty) {
    throw ArgumentError('Senaryolu savaş PvP biçimine çevrilemez.');
  }
  return {
    'v': wireVersion,
    'mode': s.mode.name,
    'seed': s.seed,
    'first': s.firstSide.name,
    if (s.gentleman != null) 'gentleman': s.gentleman!.name,
    if (!s.miracleRoundLock) 'miracleRoundLock': false,
    if (!s.kutBonuses) 'kutBonuses': false,
    if (s.toreExempt != null) 'toreExempt': s.toreExempt!.name,
    if (s.tactics) 'tactics': true,
    if (s.heavySide != null) 'heavySide': s.heavySide!.name,
    'a': encodeSide(s.a),
    'b': encodeSide(s.b),
  };
}

/// [heroById] kahraman tanımını, [tozById] takılı Töz 3'ün tanımını çözer
/// (takılı Töz tarifleri uygulamada durur, motorda değil).
BattleSetup decodeSetup(
  WireJson j, {
  required HeroDef? Function(String id) heroById,
  TozDef? Function(String id)? tozById,
}) {
  final v = _req<num>(j, 'v').toInt();
  if (v != wireVersion) {
    throw WireFormatException('Biçim sürümü uyuşmuyor: $v ≠ $wireVersion');
  }
  SideSetup side(String k) => decodeSide(
    _req<Map>(j, k).cast<String, Object?>(),
    heroById: heroById,
    tozById: tozById,
  );
  return BattleSetup(
    mode: _enum(BattleMode.values, _req<String>(j, 'mode')),
    seed: _req<num>(j, 'seed').toInt(),
    firstSide: _side(j['first']),
    gentleman: j['gentleman'] == null ? null : _side(j['gentleman']),
    miracleRoundLock: j['miracleRoundLock'] as bool? ?? true,
    kutBonuses: j['kutBonuses'] as bool? ?? true,
    toreExempt: j['toreExempt'] == null ? null : _side(j['toreExempt']),
    tactics: j['tactics'] as bool? ?? false,
    heavySide: j['heavySide'] == null ? null : _side(j['heavySide']),
    a: side('a'),
    b: side('b'),
  );
}

/// Tek tarafın kadrosu: PvP'de her oyuncu kendi tarafını böyle gönderir.
WireJson encodeSide(SideSetup s) => {
  'field': [for (final u in s.field) encodeUnit(u)],
  'bench': [for (final u in s.bench) encodeUnit(u)],
  'miracles': [for (final m in s.miracles) m.name]..sort(),
  if (s.critRing) 'ring': true,
};

SideSetup decodeSide(
  WireJson j, {
  required HeroDef? Function(String id) heroById,
  TozDef? Function(String id)? tozById,
}) {
  List<UnitSetup> units(String k) => [
    for (final u in _req<List>(j, k))
      decodeUnit(
        (u as Map).cast<String, Object?>(),
        heroById: heroById,
        tozById: tozById,
      ),
  ];
  return SideSetup(
    field: units('field'),
    bench: units('bench'),
    miracles: {
      for (final m in _req<List>(j, 'miracles'))
        _enum(MiracleId.values, m as String),
    },
    critRing: j['ring'] == true,
  );
}

WireJson encodeUnit(UnitSetup u) => {
  'hero': u.def.id,
  if (u.id != null) 'id': u.id,
  if (u.ownedTier != 1) 'tier': u.ownedTier,
  if (u.startTier != 1) 'start': u.startTier,
  if (u.bonusStars != 0) 'stars': u.bonusStars,
  // Seviye ve ekipman dahil statlar her zaman gönderilir: karşı cihazın
  // ilerlemeyi bilmesine gerek kalmaz.
  'stats': _stats(u.baseStats ?? u.def.baseStats),
  if (u.hpRatio != 1.0) 'hp': u.hpRatio,
  if (u.disobeyChance != 0) 'disobey': u.disobeyChance,
  if (!_gearEmpty(u.gear)) 'gear': _gear(u.gear),
};

UnitSetup decodeUnit(
  WireJson j, {
  required HeroDef? Function(String id) heroById,
  TozDef? Function(String id)? tozById,
}) {
  final heroId = _req<String>(j, 'hero');
  final def = heroById(heroId);
  if (def == null) throw WireFormatException('Bilinmeyen kahraman: $heroId');
  final g = j['gear'] as Map?;
  return UnitSetup(
    def: def,
    id: j['id'] as String?,
    ownedTier: (j['tier'] as num?)?.toInt() ?? 1,
    startTier: (j['start'] as num?)?.toInt() ?? 1,
    bonusStars: (j['stars'] as num?)?.toInt() ?? 0,
    baseStats: _readStats(_req<Map>(j, 'stats')),
    hpRatio: (j['hp'] as num?)?.toDouble() ?? 1.0,
    disobeyChance: (j['disobey'] as num?)?.toDouble() ?? 0,
    gear: g == null ? TozGear.none : _readGear(g, tozById),
  );
}

// ------------------------------------------------------------- yardımcılar

WireJson _stats(Stats s) => {'hp': s.hp, 'atk': s.attack, 'def': s.defense};

Stats _readStats(Map m) => Stats(
  hp: (m['hp'] as num).toInt(),
  attack: (m['atk'] as num).toInt(),
  defense: (m['def'] as num).toInt(),
);

bool _gearEmpty(TozGear g) =>
    g.siraHeal == 0 &&
    g.damageTaken == 0 &&
    g.critBonus == 0 &&
    g.evade == 0 &&
    g.healBoost == 0 &&
    g.manual == null;

WireJson _gear(TozGear g) => {
  if (g.siraHeal != 0) 'heal': g.siraHeal,
  if (g.damageTaken != 0) 'dmg': g.damageTaken,
  if (g.critBonus != 0) 'crit': g.critBonus,
  if (g.evade != 0) 'evade': g.evade,
  if (g.healBoost != 0) 'healUp': g.healBoost,
  if (g.manual != null) 'manual': g.manual!.id,
};

TozGear _readGear(Map m, TozDef? Function(String id)? tozById) {
  final manualId = m['manual'] as String?;
  TozDef? manual;
  if (manualId != null) {
    manual = tozById?.call(manualId);
    if (manual == null) {
      throw WireFormatException('Bilinmeyen takılı Töz: $manualId');
    }
  }
  return TozGear(
    siraHeal: (m['heal'] as num?)?.toDouble() ?? 0,
    damageTaken: (m['dmg'] as num?)?.toDouble() ?? 0,
    critBonus: (m['crit'] as num?)?.toDouble() ?? 0,
    evade: (m['evade'] as num?)?.toDouble() ?? 0,
    healBoost: (m['healUp'] as num?)?.toDouble() ?? 0,
    manual: manual,
  );
}

T _req<T>(Map j, String k) {
  final v = j[k];
  if (v is! T) throw WireFormatException('Eksik ya da hatalı alan: $k');
  return v;
}

Side _side(Object? v) => _enum(Side.values, v as String? ?? '');

T _enum<T extends Enum>(List<T> values, String name) {
  for (final e in values) {
    if (e.name == name) return e;
  }
  throw WireFormatException('Bilinmeyen değer: $name');
}
