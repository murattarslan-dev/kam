/// Kişilikli savaş botu.
///
/// Bot motorun dışında karar verir, motora yalnız hamle gönderir; kararları
/// [BotPersonality] ağırlıklarıyla şekillenir. Hazırlık maçında oyuncu
/// rakibin kişiliğini seçer ya da ayarlar. İleride oyuncunun kendi
/// savaşlarından çıkarılan "tarz profili" (dijital kopya) da aynı
/// ağırlıklara çevrilecek.
library;

import 'dart:math';

import 'actions.dart';
import 'engine.dart';
import 'miracles.dart';
import 'model.dart';
import 'rules.dart';
import 'state.dart';

/// Botun saldırı hedefi seçme yolu.
enum BotTargeting {
  /// Öldürebileceğini, yoksa canı en az kalanı vurur.
  finisher,

  /// Saldırısı en yüksek düşmanı vurur.
  threat,

  /// Element üstünlüğü olan düşmanı vurur.
  advantage,

  /// Öldürme, verilen hasar ve kalan canı birlikte tartar.
  balanced,
}

/// Botun karar ağırlıkları. Sayılar 0-1 arasıdır.
class BotPersonality {
  const BotPersonality({
    this.aggression = 0.5,
    this.kutSaving = 0.3,
    this.evolve = 0.5,
    this.toz = 0.5,
    this.miracle = 0.5,
    this.withdraw = 0.3,
    this.skill = 0.8,
    this.targeting = BotTargeting.balanced,
  });

  /// Saldırganlık: yüksekse hasar Töz'leri önce, kalkan/şifa ancak can
  /// çok düşünce; düşükse önce korunur ve iyileşir.
  final double aggression;

  /// Kut biriktirme: mucize için ayrılan Kut payı (1 = 12 Kut).
  final double kutSaving;

  /// Evrim isteği: 1 Kut yeter yetmez evrimleşir, 0 artan Kut'la.
  final double evolve;

  /// Töz isteği: 1 bekleme biter bitmez kullanır, 0 artan Kut'la.
  final double toz;

  /// Mucize isteği: 0 hiç kullanmaz, 1 ilk fırsatta.
  final double miracle;

  /// Kenara çekme: canı azalan kahramanı dinlendirmek için çekme eğilimi
  /// (0 hiç çekmez).
  final double withdraw;

  /// Ustalık: düşükse hedefi ve zamanlamayı ara ara şaşırır.
  final double skill;

  final BotTargeting targeting;

  /// Mucize için ayrılan Kut.
  int get kutReserve => (kutSaving * 12).round();

  /// Bu oranın altındaki kahraman kenara çekilir (0 = hiç).
  double get withdrawBelow => withdraw <= 0 ? 0 : 0.12 + 0.3 * withdraw;

  /// Hata olasılığı (hedef ya da zamanlama şaşırma).
  double get mistakeChance => (1 - skill).clamp(0.0, 1.0) * 0.35;

  BotPersonality copyWith({
    double? aggression,
    double? kutSaving,
    double? evolve,
    double? toz,
    double? miracle,
    double? withdraw,
    double? skill,
    BotTargeting? targeting,
  }) => BotPersonality(
    aggression: aggression ?? this.aggression,
    kutSaving: kutSaving ?? this.kutSaving,
    evolve: evolve ?? this.evolve,
    toz: toz ?? this.toz,
    miracle: miracle ?? this.miracle,
    withdraw: withdraw ?? this.withdraw,
    skill: skill ?? this.skill,
    targeting: targeting ?? this.targeting,
  );

  Map<String, Object> toJson() => {
    'aggression': aggression,
    'kutSaving': kutSaving,
    'evolve': evolve,
    'toz': toz,
    'miracle': miracle,
    'withdraw': withdraw,
    'skill': skill,
    'targeting': targeting.name,
  };

  factory BotPersonality.fromJson(Map<String, Object?> j) {
    double d(String k, double def) => (j[k] as num?)?.toDouble() ?? def;
    return BotPersonality(
      aggression: d('aggression', 0.5),
      kutSaving: d('kutSaving', 0.3),
      evolve: d('evolve', 0.5),
      toz: d('toz', 0.5),
      miracle: d('miracle', 0.5),
      withdraw: d('withdraw', 0.3),
      skill: d('skill', 0.8),
      targeting: BotTargeting.values.firstWhere(
        (t) => t.name == j['targeting'],
        orElse: () => BotTargeting.balanced,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BotPersonality &&
      other.aggression == aggression &&
      other.kutSaving == kutSaving &&
      other.evolve == evolve &&
      other.toz == toz &&
      other.miracle == miracle &&
      other.withdraw == withdraw &&
      other.skill == skill &&
      other.targeting == targeting;

  @override
  int get hashCode => Object.hash(
    aggression,
    kutSaving,
    evolve,
    toz,
    miracle,
    withdraw,
    skill,
    targeting,
  );
}

/// Hazır bot kişilikleri. Adlar ve açıklamalar arayüzdedir.
enum BotPreset {
  /// Dengeli, usta: element üstünlüğünü kollar.
  bilge(
    BotPersonality(
      aggression: 0.5,
      kutSaving: 0.35,
      evolve: 0.6,
      toz: 0.6,
      miracle: 0.6,
      withdraw: 0.35,
      skill: 1,
      targeting: BotTargeting.advantage,
    ),
  ),

  /// Saldırgan: Kut'u hemen harcar, hiç geri çekilmez.
  akinci(
    BotPersonality(
      aggression: 0.95,
      kutSaving: 0,
      evolve: 0.9,
      toz: 1,
      miracle: 0.7,
      withdraw: 0,
      skill: 0.85,
      targeting: BotTargeting.balanced,
    ),
  ),

  /// Zayıfı avlar: önce bitirebileceği kahramanı vurur.
  avci(
    BotPersonality(
      aggression: 0.75,
      kutSaving: 0.15,
      evolve: 0.6,
      toz: 0.8,
      miracle: 0.6,
      withdraw: 0.15,
      skill: 0.9,
      targeting: BotTargeting.finisher,
    ),
  ),

  /// Kut biriktirir, büyük mucizeleri bekler.
  biriktirici(
    BotPersonality(
      aggression: 0.45,
      kutSaving: 0.9,
      evolve: 0.3,
      toz: 0.3,
      miracle: 1,
      withdraw: 0.3,
      skill: 0.9,
      targeting: BotTargeting.balanced,
    ),
  ),

  /// Temkinli: korunur, iyileşir, yaralıyı dinlendirir, tehlikeliyi vurur.
  temkinli(
    BotPersonality(
      aggression: 0.15,
      kutSaving: 0.4,
      evolve: 0.5,
      toz: 0.7,
      miracle: 0.6,
      withdraw: 0.6,
      skill: 0.9,
      targeting: BotTargeting.threat,
    ),
  ),

  /// Acemi: kararsız, sık şaşırır. Kolay rakip.
  acemi(
    BotPersonality(
      aggression: 0.5,
      kutSaving: 0.2,
      evolve: 0.3,
      toz: 0.35,
      miracle: 0.2,
      withdraw: 0.1,
      skill: 0.15,
      targeting: BotTargeting.balanced,
    ),
  );

  const BotPreset(this.personality);

  final BotPersonality personality;
}

/// Kişilikli bot. Her çağrıda yapılacak tek hamleyi önerir; motor reddederse
/// arayan aynı [tried] kümesiyle yeniden sorar.
class Bot {
  Bot(this.side, {this.personality = const BotPersonality(), int seed = 0})
    : _rng = Random(seed);

  final Side side;
  final BotPersonality personality;

  /// Botun kendi rastgeleliği (hata payı). Motorun paylaşılan tohumuna
  /// dokunmaz; savaşın sonucu yalnız gönderilen hamlelerle belirlenir.
  final Random _rng;

  BotPersonality get _p => personality;

  /// Bu sırada bot şaşırdı mı (Töz/evrimi unuttu). Sıra başına bir kez
  /// çekilir.
  int _mistakeSira = -1;
  bool _forgetful = false;

  BattleAction next(Battle battle, Set<String> tried) {
    final s = battle.state;
    final me = s.sideOf(side);
    final foe = s.sideOf(side.other);
    final field = me.field.toList();
    final enemies = foe.field
        .where((u) => u.statusOf(StatusKind.untargetable) == null)
        .toList();
    if (_mistakeSira != s.sira) {
      _mistakeSira = s.sira;
      _forgetful = _rng.nextDouble() < _p.mistakeChance;
    }

    BattleAction? pick(String key, BattleAction a) {
      if (tried.contains(key)) return null;
      tried.add(key);
      return a;
    }

    // 1. Kenara çekme: yaralıyı dinlendir (yerine yedek varsa takas).
    if (_p.withdrawBelow > 0) {
      final hurt = field.where((u) => u.hpRatio < _p.withdrawBelow).toList()
        ..sort((x, y) => x.hpRatio.compareTo(y.hpRatio));
      final fresh = me.deployable.toList()
        ..sort((x, y) => y.hpRatio.compareTo(x.hpRatio));
      for (final u in hurt) {
        if (fresh.isNotEmpty && fresh.first.hpRatio > u.hpRatio + 0.3) {
          final a = pick(
            'swap${u.id}',
            Swap(side, fieldUnitId: u.id, benchUnitId: fresh.first.id),
          );
          if (a != null) return a;
        } else if (field.length > 1 && u.hpRatio < _p.withdrawBelow / 2) {
          final a = pick('withdraw${u.id}', Withdraw(side, unitId: u.id));
          if (a != null) return a;
        }
      }
    }

    // 2. Boş yuvaya yedek sür (dinlenmiş, canı en yüksek olan önce).
    final ready = me.deployable.toList()
      ..sort((x, y) => y.hpRatio.compareTo(x.hpRatio));
    for (final b in ready) {
      if (_p.withdrawBelow > 0 &&
          b.hpRatio < _p.withdrawBelow &&
          field.isNotEmpty) {
        continue;
      }
      for (var slot = 0; slot < Rules.fieldSlots; slot++) {
        if (me.atSlot(slot) == null) {
          final a = pick(
            'deploy${b.id}',
            Deploy(side, benchUnitId: b.id, slot: slot),
          );
          if (a != null) return a;
        }
      }
    }

    // 3. Mucizeler.
    final m = _miracleChoice(battle, me, foe, field, enemies, tried);
    if (m != null) return m;

    // 4. Evrim ve Töz: isteği büyük olan önce.
    final steps = <BattleAction? Function()>[
      () => _evolveChoice(me, field, pick),
      () => _tozChoice(battle, me, field, enemies, pick),
    ];
    if (_p.toz > _p.evolve) steps.insert(0, steps.removeAt(1));
    if (!_forgetful) {
      for (final step in steps) {
        final a = step();
        if (a != null) return a;
      }
    }

    // 5. Saldırılar.
    for (final u in field) {
      if (!battle.canAttackVisible(u.id) || enemies.isEmpty) continue;
      for (final t in _rankTargets(battle, u, enemies)) {
        final a = pick(
          'attack${u.id}>${t.id}',
          Attack(side, attackerId: u.id, targetId: t.id),
        );
        if (a != null) return a;
      }
    }

    return Pass(side);
  }

  /// Harcanabilir Kut: mucize için ayrılan pay düşülür. Kullanılabilecek
  /// mucize kalmadıysa ya da tavan taşacaksa pay ayrılmaz.
  int _spendable(SideState me) {
    final hasMiracle = me.availableMiracles.any(
      (id) => !me.usedMiracles.containsKey(id),
    );
    if (!hasMiracle || _p.miracle <= 0) return me.kut;
    if (me.kut >= Rules.kutCap - Rules.kutPerSira) return me.kut;
    return me.kut - _p.kutReserve;
  }

  BattleAction? _evolveChoice(
    SideState me,
    List<Unit> field,
    BattleAction? Function(String, BattleAction) pick,
  ) {
    final extra = ((1 - _p.evolve) * 4).round();
    final order = field.where((u) => u.tier < u.ownedTier).toList()
      ..sort((x, y) => y.baseStats.attack.compareTo(x.baseStats.attack));
    for (final u in order) {
      final cost = Rules.evolveCost(u.tier + 1);
      if (_spendable(me) >= cost + extra) {
        final a = pick('evolve${u.id}', Evolve(side, unitId: u.id));
        if (a != null) return a;
      }
    }
    return null;
  }

  BattleAction? _tozChoice(
    Battle battle,
    SideState me,
    List<Unit> field,
    List<Unit> enemies,
    BattleAction? Function(String, BattleAction) pick,
  ) {
    final extra = ((1 - _p.toz) * 3).round();
    final options = <(Unit, int, TozDef, bool)>[];
    for (final u in field) {
      for (final index in [2, 1]) {
        final toz = index == 1 ? u.def.toz1 : u.def.toz2;
        if (toz == null || u.tier < index + 1) continue;
        if (u.tozCooldowns[index - 1] > 0) continue;
        options.add((u, index, toz, isDefensiveToz(toz)));
      }
    }
    // Saldırgan önce hasar Töz'lerini, temkinli önce korunmayı dener.
    options.sort((x, y) {
      final dx = x.$4 ? 1 : 0, dy = y.$4 ? 1 : 0;
      return _p.aggression >= 0.5 ? dx - dy : dy - dx;
    });

    final avgHp = field.isEmpty
        ? 1.0
        : field.map((u) => u.hpRatio).reduce((a, b) => a + b) / field.length;
    final minHp = field.isEmpty ? 1.0 : field.map((u) => u.hpRatio).reduce(min);
    // Korunma/şifa eşiği: temkinli erken, saldırgan geç davranır.
    final guardLine = 0.35 + 0.45 * (1 - _p.aggression);

    for (final (u, index, toz, defensive) in options) {
      var cost = toz.kutCost;
      if (u.def.team == Team.gok) cost = max(1, cost - 1); // Bilgelik
      var need = cost + extra;
      if (!defensive && _p.aggression < 0.3) need += 1;
      if (_spendable(me) < need) continue;
      if (defensive && min(avgHp, minHp + 0.15) > guardLine) continue;

      String? target;
      switch (toz.target) {
        case TozTarget.enemy:
          if (enemies.isEmpty) continue;
          target = _rankTargets(battle, u, enemies).first.id;
        case TozTarget.ally:
          final allies =
              field.where((x) => x.id != u.id || field.length == 1).toList()
                ..sort((x, y) => x.hpRatio.compareTo(y.hpRatio));
          // Şifa/koruma en yaralıya, diğerleri (bekleme sıfırlama vb.)
          // en güçlü dosta.
          if (!defensive) {
            allies.sort(
              (x, y) => y.baseStats.attack.compareTo(x.baseStats.attack),
            );
          }
          for (final ally in allies) {
            final a = pick(
              'toz${u.id}$index>${ally.id}',
              UseToz(side, unitId: u.id, index: index, targetId: ally.id),
            );
            if (a != null) return a;
          }
          continue;
        case TozTarget.enemyResting:
          final resting = battle.state
              .sideOf(side.other)
              .units
              .where(
                (x) =>
                    x.location == UnitLocation.withdrawn &&
                    !x.banished &&
                    x.isAlive,
              );
          if (resting.isEmpty) continue;
          target = resting.first.id;
        case TozTarget.none:
          break;
      }
      final a = pick(
        'toz${u.id}$index',
        UseToz(side, unitId: u.id, index: index, targetId: target),
      );
      if (a != null) return a;
    }
    return null;
  }

  BattleAction? _miracleChoice(
    Battle battle,
    SideState me,
    SideState foe,
    List<Unit> field,
    List<Unit> enemies,
    Set<String> tried,
  ) {
    final e = _p.miracle;
    if (e <= 0 || enemies.isEmpty) return null;
    final round = battle.state.round;

    bool ready(MiracleId id) {
      final def = miracleDefs[id]!;
      return me.availableMiracles.contains(id) &&
          !me.usedMiracles.containsKey(id) &&
          me.kut >= def.kutCost &&
          round >= battle.miracleOpensAtRound(id);
    }

    BattleAction? cast(MiracleId id, {String? target}) {
      if (!ready(id)) return null;
      final key = 'm${id.name}';
      if (tried.contains(key)) return null;
      tried.add(key);
      return CastMiracle(side, miracle: id, targetId: target);
    }

    final avg = field.isEmpty
        ? 1.0
        : field.map((u) => u.hpRatio).reduce((a, b) => a + b) / field.length;
    final dead = me.units.where((u) => !u.isAlive).length;

    // Ölüleri geri getir.
    if (dead >= (e > 0.7 ? 1 : 2)) {
      final a = cast(MiracleId.yazgiBukumu);
      if (a != null) return a;
    }
    // Bitirici: canı az düşmanlar.
    final low = enemies
        .where((u) => u.hpRatio < MiracleRules.olumCagrisiThreshold)
        .length;
    if (low >= (e > 0.6 ? 1 : 2)) {
      final a = cast(MiracleId.olumCagrisi);
      if (a != null) return a;
    }
    // Şifa ve koruma.
    if (avg < 0.25 + 0.25 * e) {
      final a = cast(MiracleId.akSu);
      if (a != null) return a;
    }
    if (avg < 0.35 + 0.3 * e && enemies.length >= 2) {
      final a = cast(MiracleId.akOrtu);
      if (a != null) return a;
    }
    // Kan Bedeli: ölmek üzere olanı kurban et, diğerlerini güçlendir.
    if (field.length >= 2 && e > 0.4) {
      final sorted = field.toList()
        ..sort((x, y) => x.hpRatio.compareTo(y.hpRatio));
      if (sorted.first.hpRatio < 0.2) {
        final a = cast(MiracleId.kanBedeli, target: sorted.first.id);
        if (a != null) return a;
      }
    }
    // Kargaşa: rakip sahası dolu.
    if (enemies.length >= 3 &&
        me.kut >= miracleDefs[MiracleId.kargasa]!.kutCost + ((1 - e) * 3)) {
      final a = cast(MiracleId.kargasa);
      if (a != null) return a;
    }
    // Engellemeler.
    if (e > 0.4) {
      final strongest = enemies.toList()
        ..sort(
          (x, y) =>
              battle.effectiveAttack(y).compareTo(battle.effectiveAttack(x)),
        );
      final a = cast(MiracleId.kokBagi, target: strongest.first.id);
      if (a != null) return a;
    }
    if (e > 0.5 && foe.kut >= 10) {
      final a = cast(MiracleId.toprakMuhru);
      if (a != null) return a;
    }
    if (e > 0.5 && me.kut >= Rules.kutCap - 2) {
      final a = cast(MiracleId.susturanToprak);
      if (a != null) return a;
    }
    return null;
  }

  /// Hedefleri kişiliğe göre sıralar; usta olmayan ara ara şaşırır.
  List<Unit> _rankTargets(Battle battle, Unit attacker, List<Unit> enemies) {
    double score(Unit t) {
      final dmg = battle.damageOf(attacker, t);
      final kills = dmg >= t.hp;
      return switch (_p.targeting) {
        BotTargeting.finisher =>
          (kills ? 100000 : 0) + (1 - t.hpRatio) * 1000 + dmg / t.maxHp * 100,
        BotTargeting.threat =>
          (kills ? 500 : 0) + battle.effectiveAttack(t) * 10 + dmg / t.maxHp,
        BotTargeting.advantage =>
          (kills ? 2000 : 0) +
              Battle.elementMultiplier(attacker.def.element, t.def.element) *
                  1000 +
              dmg / t.maxHp * 100,
        BotTargeting.balanced =>
          (kills ? 100000 : 0) + dmg / t.maxHp * 1000 + (1 - t.hpRatio),
      };
    }

    final ranked = enemies.toList()
      ..sort((x, y) => score(y).compareTo(score(x)));
    if (ranked.length > 1 && _rng.nextDouble() < _p.mistakeChance) {
      ranked.insert(0, ranked.removeAt(1 + _rng.nextInt(ranked.length - 1)));
    }
    return ranked;
  }
}

/// Töz savunma/şifa amaçlı mı (bot zamanlaması için).
bool isDefensiveToz(TozDef toz) => toz.effects.any(
  (e) =>
      e is TozSelfGuard ||
      e is TozSelfHeal ||
      e is TozTeamHeal ||
      e is TozCoverAllies ||
      e is TozTeamGuard ||
      e is TozAllyHeal ||
      e is TozAllyGuard ||
      e is TozDeathWard ||
      e is TozTeamReflect ||
      e is TozRegen ||
      e is TozTransfuse ||
      e is TozCarry ||
      e is TozTakeFlight,
);
