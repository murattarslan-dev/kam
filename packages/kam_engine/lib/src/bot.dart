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

/// Botun zorluğu: aynı stratejiyi ne kadar iyi uyguladığı.
enum BotDifficulty {
  /// Öldürebileceği hedefi hesaplamaz, sık şaşırır, Töz/evrimi unutur.
  acemi,

  /// Öldürmeyi görür, ara sıra şaşırır.
  orta,

  /// Hatasız: öldürmeyi hesaplar, Töz hasarını boşa harcamaz.
  usta;

  /// Hedefi ya da zamanlamayı şaşırma olasılığı.
  double get mistakeChance => switch (this) {
    acemi => 0.3,
    orta => 0.1,
    usta => 0,
  };
}

/// Botun tarzı: altı iki kutuplu eksen. Her eksen -1 ile 1 arasıdır; 0
/// dengeli, uçlar bir tercihten vazgeçip öbürüne yaslanmaktır.
class BotPersonality {
  const BotPersonality({
    this.evolveVsSave = 0,
    this.tozVsMiracle = 0,
    this.prey = 0,
    this.basis = 0,
    this.healVsAttack = 0,
    this.endureVsRest = 0,
  });

  /// -1 Evrimci (Kut'u hemen evrime harcar) ↔ 1 Biriktiren (Kut'u Töz ve
  /// mucize için biriktirir).
  final double evolveVsSave;

  /// -1 Tözcü (biriktirdiğini Töz'e harcar) ↔ 1 Mucizeci (mucizeye saklar).
  final double tozVsMiracle;

  /// -1 Zayıfı avlar ↔ 1 Güçlüyü indirir.
  final double prey;

  /// -1 Elemente bakar ↔ 1 Statlara (ham hasara) bakar.
  final double basis;

  /// -1 Önce iyileşir/korunur ↔ 1 Önce saldırır.
  final double healVsAttack;

  /// -1 Direnir (yaralıyı sahada tutar) ↔ 1 Dinlendirir (kenara çeker).
  final double endureVsRest;

  static double _u(double v) => (v.clamp(-1.0, 1.0) + 1) / 2;

  /// 0-1: saldırganlık (önce saldırır).
  double get aggression => _u(healVsAttack);

  /// Mucize için ayrılan Kut: Mucizeci ve Biriktiren olduğu ölçüde (en çok
  /// 12), Tözcü hiç ayırmaz.
  int get kutReserve =>
      (12 * _u(tozVsMiracle) * (0.5 + 0.5 * _u(evolveVsSave))).round();

  /// Mucize isteği: Tözcü de fırsat görünce kullanır ama daha seyrek.
  double get miracleEagerness => 0.3 + 0.7 * _u(tozVsMiracle);

  /// Evrim ve Töz için harcanabilir Kut'un üstünde istenen fazladan Kut.
  /// Evrimci hemen evrimleşir; Biriktiren evrimi erteler. Tözcü Töz'ü hemen
  /// kullanır; Mucizeci Töz'e ancak bol Kut'ta harcar.
  int get evolveExtra => (4 * _u(evolveVsSave)).round();
  int get tozExtra => _u(tozVsMiracle).round();

  /// Bu oranın altındaki kahraman kenara çekilir (0 = hiç).
  double get withdrawBelow {
    final w = _u(endureVsRest);
    return w <= 0.15 ? 0 : 0.1 + 0.32 * w;
  }

  BotPersonality copyWith({
    double? evolveVsSave,
    double? tozVsMiracle,
    double? prey,
    double? basis,
    double? healVsAttack,
    double? endureVsRest,
  }) => BotPersonality(
    evolveVsSave: evolveVsSave ?? this.evolveVsSave,
    tozVsMiracle: tozVsMiracle ?? this.tozVsMiracle,
    prey: prey ?? this.prey,
    basis: basis ?? this.basis,
    healVsAttack: healVsAttack ?? this.healVsAttack,
    endureVsRest: endureVsRest ?? this.endureVsRest,
  );

  Map<String, double> toJson() => {
    'evolveVsSave': evolveVsSave,
    'tozVsMiracle': tozVsMiracle,
    'prey': prey,
    'basis': basis,
    'healVsAttack': healVsAttack,
    'endureVsRest': endureVsRest,
  };

  factory BotPersonality.fromJson(Map<String, Object?> j) {
    double d(String k) => ((j[k] as num?)?.toDouble() ?? 0).clamp(-1.0, 1.0);
    return BotPersonality(
      evolveVsSave: d('evolveVsSave'),
      tozVsMiracle: d('tozVsMiracle'),
      prey: d('prey'),
      basis: d('basis'),
      healVsAttack: d('healVsAttack'),
      endureVsRest: d('endureVsRest'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BotPersonality &&
      other.evolveVsSave == evolveVsSave &&
      other.tozVsMiracle == tozVsMiracle &&
      other.prey == prey &&
      other.basis == basis &&
      other.healVsAttack == healVsAttack &&
      other.endureVsRest == endureVsRest;

  @override
  int get hashCode => Object.hash(
    evolveVsSave,
    tozVsMiracle,
    prey,
    basis,
    healVsAttack,
    endureVsRest,
  );
}

/// Hazır kişilikler: eksenlerin uçlarından. Adlar arayüzdedir.
enum BotPreset {
  /// Bütün eksenler ortada.
  bilge(BotPersonality()),

  /// Önce saldırır, Kut'u hemen evrime ve Töz'e döker, geri çekilmez.
  akinci(
    BotPersonality(
      healVsAttack: 1,
      evolveVsSave: -0.5,
      tozVsMiracle: -1,
      endureVsRest: -1,
    ),
  ),

  /// Zayıfı avlar, ham hasara bakar.
  avci(BotPersonality(prey: -1, basis: 1, healVsAttack: 0.5)),

  /// Önce iyileşir, yaralıyı dinlendirir, en güçlüyü indirir.
  temkinli(BotPersonality(healVsAttack: -1, endureVsRest: 1, prey: 1));

  const BotPreset(this.personality);

  final BotPersonality personality;
}

/// Kişilikli bot. Her çağrıda yapılacak tek hamleyi önerir; motor reddederse
/// arayan aynı [tried] kümesiyle yeniden sorar.
class Bot {
  Bot(
    this.side, {
    this.personality = const BotPersonality(),
    this.difficulty = BotDifficulty.usta,
    this.tankFirst = false,
    this.tactics = false,
    int seed = 0,
  }) : _rng = Random(seed);

  final Side side;

  /// Hikaye savaşları (Murat 20 Ara): sahada Kalkan varsa hep önce ona
  /// saldırır; kişilik ve zorluk yalnız Kalkanlar arasında sıralar.
  final bool tankFirst;

  /// Güçlü vuruş ve Siper'i kullanır, rakibin ağır darbesine karşı oynar.
  /// Hikayedeki rakipler kullanmaz; denge ölçümünde oyuncunun yerine oynar.
  final bool tactics;
  final BotPersonality personality;
  final BotDifficulty difficulty;

  double get _mistake => difficulty.mistakeChance;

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
      _forgetful = _rng.nextDouble() < _mistake;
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
      () => _evolveChoice(battle, me, field, pick),
      () => _tozChoice(battle, me, field, enemies, pick),
    ];
    // Usta evrimi kaçırmaz: önce evrimi dener (eşiği kişiliğe göre).
    if (_p.evolveVsSave > 0 && difficulty != BotDifficulty.usta) {
      steps.insert(0, steps.removeAt(1));
    }
    if (!_forgetful) {
      for (final step in steps) {
        final a = step();
        if (a != null) return a;
      }
    }

    if (tactics && battle.tactics && !_forgetful && enemies.isNotEmpty) {
      final a = _tacticChoice(battle, me, field, enemies, pick);
      if (a != null) return a;
    }

    // 5. Saldırılar. Acemi ara sıra bir kahramanıyla saldırmayı unutur.
    for (final u in field) {
      if (!battle.canAttackVisible(u.id) || enemies.isEmpty) continue;
      if (!tried.contains('think${u.id}')) {
        tried.add('think${u.id}');
        if (_rng.nextDouble() < _mistake) tried.add('skip${u.id}');
      }
      if (tried.contains('skip${u.id}')) continue;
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

  /// Ağır darbeyi bozabiliyorsa bütün saldırılar hazırlayana gider, düz
  /// saldırılar yetmezse güçlü vuruşla. Bozulamıyorsa hedef Kalkanla takas
  /// edilir ya da Siper alır. Darbe yokken artan Kut güçlü vuruşa harcanır.
  BattleAction? _tacticChoice(
    Battle battle,
    SideState me,
    List<Unit> field,
    List<Unit> enemies,
    BattleAction? Function(String, BattleAction) pick,
  ) {
    final ready = [
      for (final u in field)
        if (battle.canAttackVisible(u.id) && !u.isRooted) u,
    ];
    if (ready.isEmpty) return null;
    BattleAction? hit(Unit u, Unit t, {required bool power}) => pick(
      'tactic${u.id}>${t.id}',
      Attack(side, attackerId: u.id, targetId: t.id, power: power),
    );

    final h = battle.state.heavy;
    final striker = h == null || h.broken
        ? null
        : enemies.where((e) => e.id == h.unitId).firstOrNull;
    if (h != null && striker != null) {
      int dmg(Unit u, {bool power = false}) => battle.damageOf(
        u,
        striker,
        multiplier:
            battle.attackMultiplierOf(u) *
            (power ? 1 + Rules.powerStrikeBonus : 1),
      );
      ready.sort((x, y) => dmg(y).compareTo(dmg(x)));
      final left = min(h.need - h.dealt(striker), striker.hp);
      var total = ready.fold(0, (a, u) => a + dmg(u));
      if (total >= left) return hit(ready.first, striker, power: false);
      final powers = min(ready.length, me.kut ~/ Rules.powerStrikeCost);
      for (final u in ready.take(powers)) {
        total += dmg(u, power: true) - dmg(u);
      }
      if (total >= left) return hit(ready.first, striker, power: true);

      final aimed = me.atSlot(h.slot);
      if (aimed != null &&
          !aimed.statuses.any((s) => s.source == Battle.guardSource)) {
        final tank = me.deployable
            .where((u) => u.def.role == Role.kalkan && u.hp > aimed.hp)
            .firstOrNull;
        if (tank != null && aimed.def.role != Role.kalkan) {
          final a = pick(
            'tacticSwap',
            Swap(side, fieldUnitId: aimed.id, benchUnitId: tank.id),
          );
          if (a != null) return a;
        }
        if (me.kut >= Rules.guardCost && ready.contains(aimed)) {
          final a = pick('tacticGuard', Guard(side, unitId: aimed.id));
          if (a != null) return a;
        }
      }
      return null;
    }
    if (me.kut < Rules.kutInterestThreshold) return null;
    ready.sort(
      (x, y) => battle.effectiveAttack(y).compareTo(battle.effectiveAttack(x)),
    );
    final u = ready.first;
    return hit(u, _rankTargets(battle, u, enemies).first, power: true);
  }

  /// Harcanabilir Kut: mucize için ayrılan pay düşülür. Kullanılabilecek
  /// mucize kalmadıysa ya da tavan taşacaksa pay ayrılmaz.
  ///
  /// Pay, sıradaki mucizenin açılmasına 4 tur kala birikmeye başlar; o
  /// zamana dek Mucizeci de Kut'unu Töz'e ve evrime harcar. Pay hiçbir
  /// zaman en ucuz Töz'e yer bırakmayacak kadar büyümez.
  int _spendable(Battle battle, SideState me) {
    final waiting = me.availableMiracles
        .where((id) => !me.usedMiracles.containsKey(id))
        .toList();
    if (waiting.isEmpty) return me.kut;
    if (me.kut >= Rules.kutCap - Rules.kutPerSira) return me.kut;
    final soonest = waiting
        .map((id) => battle.miracleOpensAtRound(id) - battle.state.round)
        .reduce(min);
    final ramp = soonest <= 0 ? 1.0 : max(0.0, 1 - soonest / 4);
    final reserve = min(_p.kutReserve * ramp, Rules.kutCap - 7.0).round();
    return me.kut - reserve;
  }

  BattleAction? _evolveChoice(
    Battle battle,
    SideState me,
    List<Unit> field,
    BattleAction? Function(String, BattleAction) pick,
  ) {
    // 2. kademe ilk Töz'ü açar: Tözcü bile oraya erken çıkar, 3. kademeyi
    // erteler.
    final order = field.where((u) => u.tier < u.ownedTier).toList()
      ..sort((x, y) {
        final t = x.tier.compareTo(y.tier);
        if (t != 0 && _p.evolveVsSave > 0) return t;
        return y.baseStats.attack.compareTo(x.baseStats.attack);
      });
    for (final u in order) {
      final cost = Rules.evolveCost(u.tier + 1);
      final extra = u.tier == 1 ? min(1, _p.evolveExtra) : _p.evolveExtra;
      if (_spendable(battle, me) >= cost + extra) {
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
    final extra = _p.tozExtra;
    final options = <(Unit, int, TozDef, bool)>[];
    for (final u in field) {
      for (final index in [3, 2, 1]) {
        final toz = u.tozAt(index);
        if (toz == null || !u.tozUnlocked(index)) continue;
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
      if (_spendable(battle, me) < need) continue;
      if (defensive && min(avgHp, minHp + 0.15) > guardLine) continue;

      String? target;
      switch (toz.target) {
        case TozTarget.enemy:
          if (enemies.isEmpty) continue;
          var ranked = _rankTargets(battle, u, enemies);
          // Usta, düz saldırının zaten öldüreceği düşmana hasar Töz'ü
          // harcamaz.
          if (difficulty == BotDifficulty.usta && !defensive) {
            ranked = ranked.where((t) => battle.damageOf(u, t) < t.hp).toList();
            if (ranked.isEmpty) continue;
          }
          target = ranked.first.id;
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
    final e = _p.miracleEagerness;
    if (enemies.isEmpty) return null;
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
    final maxAtk = enemies
        .map(battle.effectiveAttack)
        .fold<double>(1, (a, b) => max(a, b));
    final killBonus = switch (difficulty) {
      BotDifficulty.acemi => 0.0,
      BotDifficulty.orta => 2.0,
      BotDifficulty.usta => 3.0,
    };
    final weakW = (1 - _p.prey) / 2, threatW = (1 + _p.prey) / 2;
    final elemW = (1 - _p.basis) / 2, statW = (1 + _p.basis) / 2;
    double score(Unit t) {
      final dmg = battle.damageOf(attacker, t);
      final kills = dmg >= t.hp;
      final elem =
          Battle.elementMultiplier(attacker.def.element, t.def.element) - 0.5;
      return (kills ? killBonus : 0) +
          weakW * (1 - t.hpRatio) +
          threatW * battle.effectiveAttack(t) / maxAtk +
          elemW * elem +
          statW * (dmg / t.maxHp).clamp(0.0, 1.0);
    }

    final ranked = enemies.toList()
      ..sort((x, y) => score(y).compareTo(score(x)));
    // Usta, başka seçenek varsa karşıt elemente (×0,5) vurmaz.
    if (difficulty == BotDifficulty.usta) {
      bool weak(Unit t) =>
          Battle.elementMultiplier(attacker.def.element, t.def.element) < 1;
      if (ranked.any((t) => !weak(t))) {
        ranked.sort((x, y) => (weak(x) ? 1 : 0) - (weak(y) ? 1 : 0));
      }
    }
    if (ranked.length > 1 && _rng.nextDouble() < _mistake) {
      ranked.insert(0, ranked.removeAt(1 + _rng.nextInt(ranked.length - 1)));
    }
    if (tankFirst) {
      // Sıralamayı bozmadan Kalkanları öne al.
      final tanks = ranked.where((t) => t.def.role == Role.kalkan).toList();
      if (tanks.isNotEmpty) {
        return [...tanks, ...ranked.where((t) => t.def.role != Role.kalkan)];
      }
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
