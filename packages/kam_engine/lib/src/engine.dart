/// Savaş motoru: hamleleri doğrular ve uygular.
///
/// Aynı kurulum ve aynı hamle dizisi her cihazda aynı sonucu verir. Motorun
/// içinde saat, ağ ya da `dart:math` rastgeleliği yoktur.
library;

import 'actions.dart';
import 'miracles.dart';
import 'model.dart';
import 'rng.dart';
import 'rules.dart';
import 'setup.dart';
import 'state.dart';

class Battle {
  Battle._(
    this.state,
    this.scenario,
    this.gentleman,
    this.miracleRoundLock,
    this.toreExempt,
    this.kutBonuses,
    this.tactics,
    this.heavySide,
    this.critRing,
  );

  /// Kurulumdan savaşı başlatır; ilk sıra açılmış olarak döner.
  factory Battle.start(BattleSetup setup) {
    _validateSide(setup.a);
    _validateSide(setup.b);
    if (setup.gentleman != null && setup.gentleman == setup.firstSide) {
      throw ArgumentError('Sırayı rakibe veren taraf ilk başlayamaz.');
    }
    final sides = {
      Side.a: _buildSide(Side.a, setup.a),
      Side.b: _buildSide(Side.b, setup.b),
    };
    sides[setup.firstSide.other]!.kut += Rules.secondPlayerBonusKut;
    final state = BattleState(
      mode: setup.mode,
      sides: sides,
      firstSide: setup.firstSide,
      rng: BattleRng(setup.seed),
    );
    final battle = Battle._(
      state,
      setup.scenario,
      setup.gentleman,
      setup.miracleRoundLock,
      setup.toreExempt,
      setup.kutBonuses,
      setup.tactics,
      setup.heavySide,
      setup.critRing,
    );
    battle.openingEvents = battle._startSira();
    return battle;
  }

  /// Kurulumu ve hamle günlüğünü baştan oynatır (PvP'de yeniden bağlanma,
  /// kayıt doğrulama).
  factory Battle.replay(BattleSetup setup, Iterable<BattleAction> actions) {
    final battle = Battle.start(setup);
    for (final action in actions) {
      final result = battle.apply(action);
      if (!result.accepted) {
        throw StateError('Günlükte geçersiz hamle: ${result.rejection}');
      }
    }
    return battle;
  }

  final BattleState state;
  final List<ScenarioEvent> scenario;

  /// Sırayı rakibe veren taraf (PvP centilmenliği); gizli kritik bonusu alır.
  final Side? gentleman;

  /// Mucizelerin tur kilidi açık mı (BattleSetup.miracleRoundLock).
  final bool miracleRoundLock;

  /// Töre cezasından muaf taraf (BattleSetup.toreExempt).
  final Side? toreExempt;

  /// Kut faizi ve Kut gücü açık mı (BattleSetup.kutBonuses).
  final bool kutBonuses;

  /// Güçlü vuruş ve Siper açık mı (BattleSetup.tactics).
  final bool tactics;

  /// Ağır darbe hazırlayan taraf (BattleSetup.heavySide).
  final Side? heavySide;

  /// Kritikte zamanlama halkası açık mı (BattleSetup.critRing).
  final bool critRing;

  /// Uygulanan hamlenin halka çarpanı; yalnız hamleyi yapanın düşmana inen
  /// kritiklerine işler.
  int? _critPercent;

  /// [action] düşmana kritik vuracak mı: ilk kritiği yiyecek düşmanın
  /// kimliği, yoksa null. Savaşı değiştirmez; arayüz hamleyi uygulamadan
  /// önce zamanlama halkasını bununla açar.
  String? critTargetOf(BattleAction action) {
    if (!critRing || (action is! Attack && action is! UseToz)) return null;
    final trial = Battle._(
      state.copy(),
      scenario,
      gentleman,
      miracleRoundLock,
      toreExempt,
      kutBonuses,
      tactics,
      heavySide,
      critRing,
    );
    final foes = {for (final u in state.sideOf(action.side.other).units) u.id};
    for (final e in trial.apply(action).events) {
      if (e is DamageDealt && e.crit && foes.contains(e.targetId)) {
        return e.targetId;
      }
    }
    return null;
  }

  /// [id] mucizesinin kullanılabileceği ilk tur.
  int miracleOpensAtRound(MiracleId id) =>
      miracleRoundLock ? miracleDefs[id]!.unlockAfterRound + 1 : 1;

  /// İlk sıranın açılış olayları.
  List<BattleEvent> openingEvents = const [];

  List<BattleEvent> _events = [];

  /// Oyuncuya duyurulmuş süren kurallar ve Kut eşikleri. Yalnız bildirim
  /// içindir: savaşın durumuna (özetine) girmez, sonucu etkilemez.
  final _announced = <String, ActiveRule>{};
  final _kutAnnounced = {Side.a: 0, Side.b: 0};
  final _kutFullSaid = <Side>{};

  // ---------------------------------------------------------------------
  // Kurulum

  static void _validateSide(SideSetup s) {
    if (s.field.isEmpty || s.field.length > Rules.fieldSlots) {
      throw ArgumentError('Sahada 1-${Rules.fieldSlots} kahraman olmalı');
    }
    if (s.bench.length > Rules.benchSize) {
      throw ArgumentError('Yedekte en fazla ${Rules.benchSize} kahraman olur');
    }
  }

  static SideState _buildSide(Side side, SideSetup setup) {
    final units = <Unit>[];
    var i = 0;
    for (final (index, u) in setup.field.indexed) {
      units.add(
        _buildUnit(
          side,
          u,
          u.id ?? '${side.name}${i++}',
          UnitLocation.field,
          index,
        ),
      );
    }
    for (final u in setup.bench) {
      units.add(
        _buildUnit(
          side,
          u,
          u.id ?? '${side.name}${i++}',
          UnitLocation.bench,
          null,
        ),
      );
    }
    final s = SideState(side: side, units: units, kut: Rules.startingKut);
    s.availableMiracles.addAll(setup.miracles);
    return s;
  }

  static Unit _buildUnit(
    Side side,
    UnitSetup u,
    String id,
    UnitLocation loc,
    int? slot,
  ) {
    final unit = Unit(
      id: id,
      def: u.def,
      side: side,
      ownedTier: u.ownedTier.clamp(1, 3),
      bonusStars: u.bonusStars.clamp(0, Rules.starsPerTier),
      tier: u.startTier.clamp(1, u.ownedTier.clamp(1, 3)),
      baseStats: u.baseStats ?? u.def.baseStats,
      hp: 0,
      location: loc,
      slot: slot,
      disobeyChance: u.disobeyChance.clamp(0.0, 1.0),
      gear: u.gear,
    );
    unit.hp = (unit.maxHp * u.hpRatio.clamp(0.0, 1.0)).round().clamp(
      1,
      unit.maxHp,
    );
    return unit;
  }

  // ---------------------------------------------------------------------
  // Hamle uygulama

  ActionResult apply(BattleAction action) {
    if (state.isOver) {
      return const ActionResult.rejected(Rejection(RejectionCode.battleOver));
    }
    final pending = state.pendingRetreat;
    if (pending != null) {
      // Çekilme isteği varken yalnız rakibin cevabı kabul edilir.
      if (action is! RetreatAnswer || action.side != pending.other) {
        return const ActionResult.rejected(
          Rejection(RejectionCode.retreatPending),
        );
      }
    } else if (action is RetreatAnswer) {
      return const ActionResult.rejected(
        Rejection(RejectionCode.noRetreatToAnswer),
      );
    } else if (action.side != state.current) {
      return const ActionResult.rejected(Rejection(RejectionCode.notYourTurn));
    }
    _events = [];
    _critPercent = !critRing
        ? null
        : switch (action) {
            Attack(:final critPercent) || UseToz(:final critPercent) =>
              critPercent?.clamp(Rules.critRingMin, Rules.critRingMax),
            _ => null,
          };
    final rejection = switch (action) {
      Attack a => _attack(a),
      Guard g => _guard(g),
      UseToz t => _useToz(t),
      Evolve e => _evolve(e),
      Swap s => _swap(s),
      Deploy d => _deploy(d),
      Withdraw w => _withdraw(w),
      CastMiracle m => _castMiracle(m),
      Pass _ => _pass(),
      SiraTimeout _ => _timeout(),
      Retreat r => _retreat(r),
      RetreatAnswer r => _answerRetreat(r),
    };
    _critPercent = null;
    if (rejection != null) return ActionResult.rejected(rejection);
    if (action is! SiraTimeout && action is! RetreatAnswer) {
      state.sideOf(action.side).consecutiveTimeouts = 0;
    }
    _afterAction();
    // Sıra kendiliğinden bitmez (Murat 18 Ara): saldırılar bitse de oyuncu
    // Töz, evrim ya da mucize kullanabilir; sırayı Pass (SIRAYI BİTİR) bitirir.
    return ActionResult.accepted(List.unmodifiable(_events));
  }

  /// Arayüz için: bu kahraman şu an saldırabilir mi? Gizli kilitleri
  /// (Kök Bağı) hesaba katmaz; onlar ancak denenince ortaya çıkar.
  bool canAttackVisible(String unitId) {
    final u = state.unitById(unitId);
    return u != null &&
        u.side == state.current &&
        u.onField &&
        !u.attackedThisSira &&
        !_justDeployedYer(u);
  }

  Rejection? _attack(Attack a) {
    final attacker = _ownFieldUnit(a.side, a.attackerId);
    if (attacker is Rejection) return attacker;
    final u = attacker as Unit;
    final blocked = _actBlock(u);
    if (blocked != null) return blocked;
    final target = state.unitById(a.targetId);
    if (target == null || target.side == a.side || !target.onField) {
      return const Rejection(RejectionCode.invalidTarget);
    }
    if (!_tauntAllows(target, u)) {
      return const Rejection(RejectionCode.mustTargetTaunt);
    }
    if (target.statusOf(StatusKind.untargetable) != null) {
      return const Rejection(RejectionCode.invalidTarget);
    }

    if (a.power) {
      if (!tactics) return const Rejection(RejectionCode.tacticsOff);
      if (state.sideOf(a.side).kut < Rules.powerStrikeCost) {
        return const Rejection(RejectionCode.notEnoughKut);
      }
    }

    // Uyumu düşük kahraman emri dinlemeyebilir: saldırı hakkı yanar.
    if (u.disobeyChance > 0 && state.rng.chance(u.disobeyChance)) {
      u.attackedThisSira = true;
      u.bonusAttackPending = false;
      _events.add(UnitDisobeyed(u.id));
      return null;
    }

    if (a.power) _spendKut(a.side, Rules.powerStrikeCost);
    _strike(
      u,
      target,
      bonus: a.power ? Rules.powerStrikeBonus : 0,
      cause: a.power ? powerStrikeCause : null,
    );
    return null;
  }

  /// Güçlü vuruş, Siper ve ağır darbenin olaylardaki adı.
  static const powerStrikeCause = 'gucluVurus';
  static const guardSource = 'siper';
  static const heavyCause = 'agirDarbe';

  /// Siper: saldırı hakkı ve Kut karşılığı rakibin sonraki sırasında zırh.
  Rejection? _guard(Guard g) {
    if (!tactics) return const Rejection(RejectionCode.tacticsOff);
    final found = _ownFieldUnit(g.side, g.unitId);
    if (found is Rejection) return found;
    final u = found as Unit;
    final blocked = _actBlock(u);
    if (blocked != null) return blocked;
    if (state.sideOf(g.side).kut < Rules.guardCost) {
      return const Rejection(RejectionCode.notEnoughKut);
    }
    _spendKut(g.side, Rules.guardCost);
    u
      ..attackedThisSira = true
      ..bonusAttackPending = false;
    u.statuses.add(
      Status(
        kind: StatusKind.damageReduction,
        value: Rules.guardReduction,
        ticksLeft: 1,
        tickOn: g.side.other,
        source: guardSource,
        sourceSide: g.side,
        sourceUnitId: u.id,
      ),
    );
    _events.add(StatusApplied(u.id, StatusKind.damageReduction, guardSource));
    return null;
  }

  /// Oyuncu tarafının sırası başlarken rakibin ağır darbesi hazırlanır.
  void _prepareHeavy() {
    final side = heavySide;
    if (side == null || state.current == side) return;
    if (!Rules.heavyDue(state.round)) return;
    Unit? striker;
    for (final u in _sortedField(side)) {
      if (striker == null || effectiveAttack(u) > effectiveAttack(striker)) {
        striker = u;
      }
    }
    final targets = _sortedField(side.other).toList();
    if (striker == null || targets.isEmpty) return;
    final target = targets[state.rng.nextInt(targets.length)];
    var plain = 0;
    for (final u in targets) {
      plain += damageOf(u, striker);
    }
    final need = (plain * Rules.heavyBreakFactor).round();
    state.heavy = HeavyBlow(
      unitId: striker.id,
      slot: target.slot!,
      hpAtStart: striker.hp,
      need: need < 1 ? 1 : need,
    );
    _events.add(HeavyPrepared(striker.id, target.id, state.heavy!.need));
  }

  /// Hazırlayan yeterince hasar aldıysa ya da düştüyse darbe bozulur.
  void _checkHeavyBroken() {
    final h = state.heavy;
    if (h == null || h.broken) return;
    final u = state.unitById(h.unitId);
    if (u == null || !u.onField || h.hpAtStart - u.hp >= h.need) {
      h.broken = true;
      _events.add(HeavyBroken(h.unitId));
    }
  }

  /// Ağır darbe hazırlayanın sırası başında iner: hedef yuvadaki kahramana
  /// (takas edildiyse yerine geçene); yuva boşsa sahadaki ilk kahramana.
  /// Üstüne çeken ya da kuruklayan varsa ona. Bozulduysa saldırı hakkı yanar.
  void _landHeavy() {
    final h = state.heavy;
    if (h == null || state.current != heavySide) return;
    state.heavy = null;
    final u = state.unitById(h.unitId);
    if (u == null || !u.onField) return;
    u.attackedThisSira = true;
    if (h.broken) return;
    if (u.isRooted) {
      _events.add(HeavyBroken(u.id));
      return;
    }
    final target = _heavyTarget(h, u);
    if (target == null) {
      _events.add(HeavyBroken(u.id));
      return;
    }
    _strike(u, target, bonus: Rules.heavyMultiplier - 1, cause: heavyCause);
  }

  Unit? _heavyTarget(HeavyBlow h, Unit striker) {
    final foe = striker.side.other;
    bool can(Unit t) =>
        _tauntAllows(t, striker) && t.statusOf(StatusKind.untargetable) == null;
    final aimed = state.sideOf(foe).atSlot(h.slot);
    if (aimed != null && can(aimed)) return aimed;
    return _sortedField(foe).where(can).firstOrNull;
  }

  /// Arayüz için: hazırlanan ağır darbe şu an inse kime, ne kadar vurur
  /// (kritik ve ıska hariç). Hazırlanan darbe yoksa null.
  ({Unit striker, Unit? target, int damage})? get heavyPreview {
    final h = state.heavy;
    final u = h == null ? null : state.unitById(h.unitId);
    if (h == null || u == null) return null;
    final t = u.onField ? _heavyTarget(h, u) : null;
    return (
      striker: u,
      target: t,
      damage: t == null
          ? 0
          : damageOf(
              u,
              t,
              multiplier: attackMultiplierOf(u) * Rules.heavyMultiplier,
            ),
    );
  }

  /// Saldırının vuruş kısmı: şaşkınlık ve öfke körlüğü yön değiştirebilir.
  void _strike(Unit u, Unit target, {double bonus = 0, String? cause}) {
    var actual = target;
    var redirected = false;
    final confused = u.statusOf(StatusKind.confused);
    if (confused != null) {
      u.statuses.remove(confused);
      final allies = _sortedField(u.side).where((x) => x.id != u.id).toList();
      if (allies.isNotEmpty) {
        actual = allies[state.rng.nextInt(allies.length)];
        redirected = true;
        _tell(BattleRule.lostWay, u, target: actual);
      }
    }
    if (!redirected &&
        u.def.team == Team.yeralti &&
        u.hpRatio < Rules.yeraltiLowHpThreshold) {
      final allies = _sortedField(u.side).where((x) => x.id != u.id).toList();
      if (allies.isNotEmpty && state.rng.chance(Rules.yeraltiOfkeChance)) {
        actual = allies[state.rng.nextInt(allies.length)];
        redirected = true;
        _tell(BattleRule.blindRage, u, target: actual);
      }
    }
    u.attackedThisSira = true;
    final multiplier = attackMultiplierOf(u);
    final empowered = _empowermentOf(u);
    if (empowered != null) u.statuses.remove(empowered);
    if (u.bonusAttackPending) {
      u.bonusAttackPending = false;
      u.bonusAttacksThisSira += 1;
    }
    _hit(
      u,
      actual,
      redirected: redirected,
      multiplier: multiplier * (1 + bonus),
      cause: cause,
    );
  }

  Status? _empowermentOf(Unit u) => u.statusOf(StatusKind.untargetable) != null
      ? null
      : u.statusOf(StatusKind.empowered);

  /// [u]'nun sıradaki düz saldırısının çarpanı: güçlenme ve Dişine Kan
  /// Değen'in ek saldırı artışı. Arayüz tahmini de bunu kullanır.
  double attackMultiplierOf(Unit u, {List<DamageFactor>? trace}) {
    var multiplier = 1.0;
    final empowered = _empowermentOf(u);
    if (empowered != null) {
      multiplier += empowered.value;
      trace?.add(
        DamageFactor(
          DamageFactorKind.status,
          1 + empowered.value,
          status: StatusKind.empowered,
          source: empowered.source,
        ),
      );
    }
    final p = u.def.passive;
    if (u.bonusAttackPending && p?.kind == PassiveKind.extraAttackOnKill) {
      final v = p!.valuesFor(u.tier)[0];
      multiplier += v;
      if (v > 0) {
        trace?.add(
          DamageFactor(
            DamageFactorKind.rule,
            1 + v,
            rule: BattleRule.bloodFang,
          ),
        );
      }
    }
    return multiplier;
  }

  Rejection? _useToz(UseToz t) {
    final found = _ownFieldUnit(t.side, t.unitId);
    if (found is Rejection) return found;
    final u = found as Unit;
    // Töz sahip olunan kademeyle açılır; savaş içi evrim gerekmez
    // (Murat 18 Ara): 3. kademeye sahip kahraman 1. kademede de Töz 2'yi
    // kullanır. Takılı Töz (3) her zaman açık.
    final toz = u.tozAt(t.index);
    if (toz == null || !u.tozUnlocked(t.index)) {
      return const Rejection(RejectionCode.tozNotUnlocked);
    }
    // Töz saldırı hakkını harcamaz: saldırıdan önce ya da sonra kullanılabilir.
    final rooted = u.statusOf(StatusKind.rooted);
    if (rooted != null) {
      return Rejection(
        RejectionCode.locked,
        source: rooted.source,
        sourceSide: rooted.sourceSide,
      );
    }
    final lock = state.active.effectOf(SideEffectKind.tozLock);
    if (lock != null) {
      return Rejection(
        RejectionCode.locked,
        source: lock.source,
        sourceSide: state.current.other,
      );
    }
    if (u.tozCooldowns[t.index - 1] > 0) {
      return const Rejection(RejectionCode.onCooldown);
    }
    final cost = _tozCost(u, toz);
    if (state.active.kut < cost) {
      return const Rejection(RejectionCode.notEnoughKut);
    }
    Unit? target;
    if (toz.target == TozTarget.enemy) {
      target = state.unitById(t.targetId ?? '');
      if (target == null || target.side == t.side || !target.onField) {
        return const Rejection(RejectionCode.invalidTarget);
      }
      if (!_tauntAllows(target, u)) {
        return const Rejection(RejectionCode.mustTargetTaunt);
      }
      if (target.statusOf(StatusKind.untargetable) != null) {
        return const Rejection(RejectionCode.invalidTarget);
      }
    } else if (toz.target == TozTarget.enemyResting) {
      target = state.unitById(t.targetId ?? '');
      if (target == null ||
          target.side == t.side ||
          target.location != UnitLocation.withdrawn ||
          target.banished) {
        return const Rejection(RejectionCode.invalidTarget);
      }
    } else if (toz.target == TozTarget.ally) {
      target = state.unitById(t.targetId ?? '');
      if (target == null || target.side != t.side || !target.onField) {
        return const Rejection(RejectionCode.invalidTarget);
      }
      if (target.id == u.id &&
          toz.effects.any((e) => e is TozResetCooldowns || e is TozTransfuse)) {
        return const Rejection(RejectionCode.invalidTarget);
      }
    }

    for (final e in toz.effects) {
      if (e is TozTransfuse && u.hpRatio < e.minHp) {
        return const Rejection(RejectionCode.hpTooLow);
      }
    }

    _spendKut(t.side, cost);
    u.tozCooldowns[t.index - 1] = toz.cooldown;
    _events.add(TozUsed(u.id, toz.id));
    for (final effect in toz.effects) {
      switch (effect) {
        case TozDamage d:
          if (target != null && target.isAlive) {
            _hit(
              u,
              target,
              multiplier: d.multiplier,
              ignoreDefense: d.ignoreDefense,
              cause: toz.id,
            );
          }
        case TozTeamAttackBuff b:
          for (final ally in _sortedField(t.side)) {
            ally.statuses.add(
              Status(
                kind: StatusKind.attackBuff,
                value: b.percent,
                lowHpValue: b.lowHpPercent,
                lowHpThreshold: b.lowHpThreshold,
                ticksLeft: b.sira,
                tickOn: t.side,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(ally.id, StatusKind.attackBuff, toz.id));
          }
        case TozSelfGuard g:
          final kinds = [
            (StatusKind.damageReduction, g.reduction),
            (StatusKind.reflect, g.reflect),
            if (g.taunt) (StatusKind.taunt, 1.0),
          ];
          for (final (kind, value) in kinds) {
            u.statuses.add(
              Status(
                kind: kind,
                value: value,
                ticksLeft: g.enemySira,
                tickOn: t.side.other,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(u.id, kind, toz.id));
          }
        case TozSelfHeal h:
          _heal(u, (u.maxHp * h.percent).round(), by: u.id, cause: toz.id);
        case TozStealKut k:
          final enemy = state.sideOf(t.side.other);
          final taken = k.amount.clamp(0, enemy.kut);
          if (taken > 0) {
            _spendKut(t.side.other, taken);
            _gainKut(t.side, taken);
          } else if (target != null && target.isAlive) {
            _hit(u, target, multiplier: k.fallbackMultiplier, cause: toz.id);
          }
        case TozAreaDamage d:
          for (final enemy in _sortedField(t.side.other)) {
            if (enemy.isAlive &&
                enemy.onField &&
                enemy.statusOf(StatusKind.untargetable) == null) {
              _hit(u, enemy, multiplier: d.multiplier, cause: toz.id);
            }
          }
        case TozTeamGuard g:
          for (final ally in _sortedField(t.side)) {
            ally.statuses.add(
              Status(
                kind: StatusKind.damageReduction,
                value: g.reduction,
                ticksLeft: g.enemySira,
                tickOn: t.side.other,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(
              StatusApplied(ally.id, StatusKind.damageReduction, toz.id),
            );
          }
        case TozPoison p:
          if (target != null && target.isAlive) {
            target.statuses.add(
              Status(
                kind: StatusKind.poison,
                value: p.percent,
                ticksLeft: p.sira,
                tickOn: target.side,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(target.id, StatusKind.poison, toz.id));
          }
        case TozAllyHeal h:
          if (target != null && target.isAlive) {
            _heal(
              target,
              (target.maxHp * h.percent).round(),
              by: u.id,
              cause: toz.id,
            );
          }
        case TozAllyGuard g:
          if (target != null && target.isAlive) {
            target.statuses.add(
              Status(
                kind: StatusKind.damageReduction,
                value: g.reduction,
                ticksLeft: g.enemySira,
                tickOn: t.side.other,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(
              StatusApplied(target.id, StatusKind.damageReduction, toz.id),
            );
          }
        case TozConfuse _:
          if (target != null && target.isAlive) {
            target.statuses.add(
              Status(
                kind: StatusKind.confused,
                value: 1,
                ticksLeft: 1,
                tickOn: target.side,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(target.id, StatusKind.confused, toz.id));
          }
        case TozMultiHit h:
          for (var i = 0; i < h.hits; i++) {
            if (target == null || !target.isAlive || !u.isAlive) break;
            _hit(u, target, multiplier: h.multiplier, cause: toz.id);
          }
        case TozTakeFlight f:
          u.statuses
            ..add(
              Status(
                kind: StatusKind.untargetable,
                value: 1,
                ticksLeft: f.enemySira,
                tickOn: t.side.other,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            )
            ..add(
              Status(
                kind: StatusKind.empowered,
                value: f.nextAttackBonus,
                ticksLeft: f.enemySira + 1,
                tickOn: t.side,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
          _events.add(StatusApplied(u.id, StatusKind.untargetable, toz.id));
        case TozDeathWard w:
          if (target != null && target.isAlive) {
            target.statuses.add(
              Status(
                kind: StatusKind.deathWard,
                value: 1,
                ticksLeft: w.enemySira,
                tickOn: t.side.other,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(target.id, StatusKind.deathWard, toz.id));
          }
        case TozCurse c:
          u.statuses
            ..removeWhere((st) => st.kind == StatusKind.curseAura)
            ..add(
              Status(
                kind: StatusKind.curseAura,
                value: c.attackDown,
                ticksLeft: c.enemySira,
                tickOn: t.side.other,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
          _events.add(StatusApplied(u.id, StatusKind.curseAura, toz.id));
        case TozRoot r:
          if (target != null && target.isAlive) {
            target.statuses.add(
              Status(
                kind: StatusKind.rooted,
                value: 1,
                ticksLeft: r.sira,
                tickOn: target.side,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(target.id, StatusKind.rooted, toz.id));
          }
        case TozPullBack _:
          if (target != null) _pullBack(target);
        case TozTransfuse x:
          if (target != null && target.isAlive) {
            final give = (u.maxHp * x.give).round().clamp(0, u.hp - 1);
            u.hp -= give;
            _events.add(HpLost(u.id, give, toz.id));
            _heal(target, (give * x.ratio).round(), by: u.id, cause: toz.id);
          }
        case TozTeamReflect r:
          for (final a in _sortedField(t.side)) {
            a.statuses.add(
              Status(
                kind: StatusKind.reflect,
                value: r.percent,
                ticksLeft: r.enemySira,
                tickOn: t.side.other,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(a.id, StatusKind.reflect, toz.id));
          }
        case TozDevour d:
          if (target != null && target.isAlive) {
            target.statuses.removeWhere((st) => st.isPositive);
            _hit(u, target, multiplier: d.multiplier, cause: toz.id);
          }
        case TozEclipse e:
          for (final x in _sortedField(t.side.other)) {
            x.statuses.add(
              Status(
                kind: StatusKind.blinded,
                value: e.missChance,
                ticksLeft: e.enemySira,
                tickOn: t.side.other,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(x.id, StatusKind.blinded, toz.id));
          }
        case TozCounter c:
          u.statuses
            ..removeWhere((st) => st.kind == StatusKind.counter)
            ..add(
              Status(
                kind: StatusKind.counter,
                value: c.multiplier,
                ticksLeft: c.enemySira,
                tickOn: t.side.other,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
          _events.add(StatusApplied(u.id, StatusKind.counter, toz.id));
        case TozCarry c:
          if (target != null && target.isAlive) {
            target.statuses.removeWhere((st) => !st.isPositive);
            _heal(
              target,
              (target.maxHp * c.heal).round(),
              by: u.id,
              cause: toz.id,
            );
            target.statuses.add(
              Status(
                kind: StatusKind.untargetable,
                value: 1,
                ticksLeft: c.enemySira,
                tickOn: t.side.other,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(
              StatusApplied(target.id, StatusKind.untargetable, toz.id),
            );
          }
        case TozArmorBreak a:
          if (target != null && target.isAlive) {
            target.statuses.add(
              Status(
                kind: StatusKind.defenseDown,
                value: a.percent,
                ticksLeft: a.sira,
                tickOn: target.side,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(
              StatusApplied(target.id, StatusKind.defenseDown, toz.id),
            );
          }
        case TozRegen r:
          for (final a in _sortedField(t.side)) {
            a.statuses.add(
              Status(
                kind: StatusKind.regen,
                value: r.percent,
                // Kullanıldığı sıranın sonunda bir azalır; sonraki [sira]
                // sıra başında iyileştirir.
                ticksLeft: r.sira + 1,
                tickOn: t.side,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(a.id, StatusKind.regen, toz.id));
          }
        case TozDrain d:
          if (target != null && target.isAlive) {
            final amount = (target.maxHp * d.percent * _dotScale(target))
                .round()
                .clamp(1, target.hp);
            target.hp -= amount;
            _wardDeath(target);
            _events.add(
              DamageDealt(
                sourceId: u.id,
                targetId: target.id,
                amount: amount,
                crit: false,
                miss: false,
                cause: toz.id,
              ),
            );
            if (target.hp == 0) {
              _kill(target);
              _gainKut(t.side, Rules.kutPerKill);
              _onKill(u);
            }
            Unit? lowest;
            for (final a in _sortedField(t.side)) {
              if (lowest == null || a.hpRatio < lowest.hpRatio) lowest = a;
            }
            if (lowest != null) {
              _heal(lowest, amount, by: u.id, cause: toz.id);
            }
          }
        case TozExhaust x:
          if (target != null && target.isAlive) {
            for (var i = 0; i < target.tozCooldowns.length; i++) {
              target.tozCooldowns[i] += x.cooldownAdd;
            }
            target.statuses.add(
              Status(
                kind: StatusKind.cursed,
                value: x.attackDown,
                ticksLeft: x.sira,
                tickOn: target.side,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(target.id, StatusKind.cursed, toz.id));
          }
        case TozHold h:
          if (target != null && target.isAlive) {
            target.statuses.add(
              Status(
                kind: StatusKind.held,
                value: 1,
                ticksLeft: h.sira,
                tickOn: target.side,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(target.id, StatusKind.held, toz.id));
          }
        case TozPackAttack p:
          for (final a in _sortedField(t.side)) {
            if (target == null || !target.isAlive) break;
            if (!a.isAlive) continue;
            _hit(a, target, multiplier: p.multiplier, cause: toz.id);
          }
        case TozLasso l:
          if (target != null && target.isAlive) {
            target.statuses.add(
              Status(
                kind: StatusKind.lassoed,
                value: 1,
                ticksLeft: l.sira,
                tickOn: target.side,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(target.id, StatusKind.lassoed, toz.id));
          }
        case TozAreaWeaken w:
          for (final x in _sortedField(t.side.other)) {
            if (!x.isAlive) continue;
            x.statuses.add(
              Status(
                kind: StatusKind.cursed,
                value: w.attackDown,
                ticksLeft: w.sira,
                tickOn: x.side,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(x.id, StatusKind.cursed, toz.id));
          }
        case TozSureCrit c:
          if (target != null && target.isAlive) {
            target.statuses
              ..removeWhere((st) => st.kind == StatusKind.sureCrit)
              ..add(
                Status(
                  kind: StatusKind.sureCrit,
                  value: c.hits.toDouble(),
                  ticksLeft: 1 << 20,
                  tickOn: t.side,
                  source: toz.id,
                  sourceSide: t.side,
                  sourceUnitId: u.id,
                ),
              );
            _events.add(StatusApplied(target.id, StatusKind.sureCrit, toz.id));
          }
        case TozResetCooldowns _:
          if (target != null && target.isAlive) {
            target.tozCooldowns
              ..[0] = 0
              ..[1] = 0;
          }
        case TozMark k:
          if (target != null && target.isAlive) {
            target.statuses.add(
              Status(
                kind: StatusKind.marked,
                value: k.bonus,
                ticksLeft: k.sira,
                tickOn: t.side,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(target.id, StatusKind.marked, toz.id));
          }
        case TozExecute x:
          if (target != null && target.isAlive) {
            _hit(
              u,
              target,
              // Boss'u eşik altında bitiren etkiler ona normal vuruştur.
              multiplier: target.hpRatio < x.threshold && !target.def.isBoss
                  ? x.lowMultiplier
                  : x.multiplier,
              cause: toz.id,
            );
          }
        case TozCoverAllies c:
          final kinds = [
            (StatusKind.cover, c.share),
            (StatusKind.defenseBuff, c.defenseBonus),
          ];
          for (final (kind, value) in kinds) {
            u.statuses.add(
              Status(
                kind: kind,
                value: value,
                ticksLeft: c.enemySira,
                tickOn: t.side.other,
                source: toz.id,
                sourceSide: t.side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(u.id, kind, toz.id));
          }
        case TozTeamHeal h:
          for (final ally in _sortedField(t.side)) {
            _heal(
              ally,
              (ally.maxHp * h.percent).round(),
              by: u.id,
              cause: toz.id,
            );
          }
      }
    }
    return null;
  }

  Rejection? _evolve(Evolve e) {
    final found = _ownFieldUnit(e.side, e.unitId);
    if (found is Rejection) return found;
    final u = found as Unit;
    if (u.tier >= u.ownedTier || u.tier >= 3) {
      return const Rejection(RejectionCode.maxTier);
    }
    final cost = Rules.evolveCost(u.tier + 1);
    if (state.active.kut < cost) {
      return const Rejection(RejectionCode.notEnoughKut);
    }
    _spendKut(e.side, cost);
    final ratio = u.hpRatio;
    u.tier += 1;
    u.hp = (u.maxHp * ratio).round().clamp(1, u.maxHp);
    _events.add(UnitEvolved(u.id, u.tier));
    return null;
  }

  Rejection? _swap(Swap s) {
    final found = _ownFieldUnit(s.side, s.fieldUnitId);
    if (found is Rejection) return found;
    final out = found as Unit;
    final incoming = state.unitById(s.benchUnitId);
    final notReady = _notDeployable(incoming, s.side);
    if (notReady != null) return notReady;
    final rooted =
        out.statusOf(StatusKind.rooted) ?? out.statusOf(StatusKind.held);
    if (rooted != null) {
      return Rejection(
        RejectionCode.locked,
        source: rooted.source,
        sourceSide: rooted.sourceSide,
      );
    }
    if (_withdrewThisSira(s.side)) {
      return const Rejection(RejectionCode.withdrawLimit);
    }
    final slot = out.slot!;
    _withdrawUnit(out);
    _deployUnit(incoming!, slot);
    return null;
  }

  Rejection? _deploy(Deploy d) {
    final incoming = state.unitById(d.benchUnitId);
    final notReady = _notDeployable(incoming, d.side);
    if (notReady != null) return notReady;
    if (d.slot < 0 || d.slot >= Rules.fieldSlots) {
      return const Rejection(RejectionCode.invalidSlot);
    }
    if (state.active.atSlot(d.slot) != null) {
      return const Rejection(RejectionCode.slotOccupied);
    }
    _deployUnit(incoming!, d.slot);
    return null;
  }

  Rejection? _withdraw(Withdraw w) {
    final found = _ownFieldUnit(w.side, w.unitId);
    if (found is Rejection) return found;
    final u = found as Unit;
    final rooted = u.statusOf(StatusKind.rooted) ?? u.statusOf(StatusKind.held);
    if (rooted != null) {
      return Rejection(
        RejectionCode.locked,
        source: rooted.source,
        sourceSide: rooted.sourceSide,
      );
    }
    if (state.active.field.length <= 1) {
      return const Rejection(RejectionCode.wouldEmptyField);
    }
    if (_withdrewThisSira(w.side)) {
      return const Rejection(RejectionCode.withdrawLimit);
    }
    _withdrawUnit(u);
    return null;
  }

  Rejection? _pass() {
    _endSira();
    return null;
  }

  Rejection? _retreat(Retreat r) {
    if (!state.mode.hasHumanOpponent) {
      _finish(
        BattleOutcome(winner: r.side.other, reason: OutcomeReason.retreated),
      );
      return null;
    }
    state.pendingRetreat = r.side;
    _events.add(RetreatRequested(r.side));
    return null;
  }

  Rejection? _answerRetreat(RetreatAnswer a) {
    final retreating = state.pendingRetreat!;
    state.pendingRetreat = null;
    if (a.allow) {
      _finish(BattleOutcome(winner: a.side, reason: OutcomeReason.retreated));
      return null;
    }
    // Töre: çekilen düşmana saldırılmaz. Saldıran %35 olasılıkla (paylaşılan
    // tohumdan) cezalanır: tek kahramanla, %3 canla kalır; diğerleri savaş
    // dışı kalır (canlarıyla çıkar). Ceza çıkmazsa savaş olduğu gibi sürer.
    // Son 24 saatte aynı rakibi bağışlamış taraf muaftır: zar atılmaz.
    if (a.side == toreExempt) {
      _events.add(RetreatDenied(a.side, null, exempt: true));
      return null;
    }
    if (!state.rng.chance(Rules.retreatDenyPunishChance)) {
      _events.add(RetreatDenied(a.side, null));
      return null;
    }
    final side = state.sideOf(a.side);
    final field = _sortedField(a.side).toList();
    Unit? kept;
    for (final u in field) {
      if (kept == null || u.hp > kept.hp) kept = u;
    }
    for (final u in side.units) {
      if (u == kept || !u.isAlive) continue;
      u.location = UnitLocation.withdrawn;
      u.slot = null;
      u.banished = true;
      u.statuses.clear();
    }
    if (kept != null) {
      kept.hp = (kept.maxHp * Rules.retreatDenyHpPercent).round().clamp(
        1,
        kept.maxHp,
      );
      _events.add(RetreatDenied(a.side, kept.id));
    }
    assert(retreating == state.current);
    return null;
  }

  Rejection? _timeout() {
    final side = state.active;
    side.consecutiveTimeouts += 1;
    if (side.consecutiveTimeouts >= Rules.timeoutsToForfeit) {
      _finish(
        BattleOutcome(
          winner: state.current.other,
          reason: OutcomeReason.timeout,
        ),
      );
    } else {
      _endSira();
    }
    return null;
  }

  /// [u] kahramanının [index]. Töz'ünün şu anki Kut bedeli (Gök'ün
  /// Bilgelik indirimi dahil). Töz yoksa null.
  int? tozCost(Unit u, int index) {
    final toz = u.tozAt(index);
    return toz == null ? null : _tozCost(u, toz);
  }

  /// Töz'ü baştan pasif göstermek için görünür engel: açılmamış, bekleme
  /// sürüyor ya da Kut yetmiyor. Rakibin kilitleri (Kök Bağı, Susturan
  /// Toprak) bilerek dahil DEĞİL: oyuncu kilidi denediğinde fark eder.
  Rejection? tozBlocker(Unit u, int index) {
    final toz = u.tozAt(index);
    if (toz == null || !u.tozUnlocked(index)) {
      return const Rejection(RejectionCode.tozNotUnlocked);
    }
    if (u.tozCooldowns[index - 1] > 0) {
      return const Rejection(RejectionCode.onCooldown);
    }
    if (state.sideOf(u.side).kut < _tozCost(u, toz)) {
      return const Rejection(RejectionCode.notEnoughKut);
    }
    return null;
  }

  // ---------------------------------------------------------------------
  // Mucizeler

  /// Sıradaki tarafın [id] mucizesini şu an kullanmasına (hedeften
  /// bağımsız) engel var mı? Arayüz, seçilemeyecek mucizeyi baştan pasif
  /// göstermek için kullanır.
  Rejection? miracleBlocker(MiracleId id) {
    final side = state.active;
    final def = miracleDefs[id]!;
    if (!side.availableMiracles.contains(id)) {
      return const Rejection(RejectionCode.miracleUnavailable);
    }
    if (side.usedMiracles.containsKey(id)) {
      return const Rejection(RejectionCode.miracleAlreadyUsed);
    }
    if (state.round < miracleOpensAtRound(id)) {
      return const Rejection(RejectionCode.miracleLocked);
    }
    if (side.kut < def.kutCost) {
      return const Rejection(RejectionCode.notEnoughKut);
    }
    if (id == MiracleId.kargasa &&
        _sortedField(state.current.other).length < 2) {
      return const Rejection(RejectionCode.needsTwoEnemies);
    }
    if (id == MiracleId.kanBedeli && _sortedField(state.current).length < 2) {
      return const Rejection(RejectionCode.needsAnotherAlly);
    }
    return null;
  }

  Rejection? _castMiracle(CastMiracle m) {
    final side = state.active;
    final def = miracleDefs[m.miracle]!;
    if (miracleBlocker(m.miracle) case final r?) return r;

    final enemies = _sortedField(state.current.other).toList();
    final allies = _sortedField(state.current).toList();
    Unit? target;
    switch (def.target) {
      case MiracleTarget.enemyUnit:
        target = state.unitById(m.targetId ?? '');
        if (target == null || target.side == state.current || !target.onField) {
          return const Rejection(RejectionCode.invalidTarget);
        }
      case MiracleTarget.ownUnit:
        target = state.unitById(m.targetId ?? '');
        if (target == null || target.side != state.current || !target.onField) {
          return const Rejection(RejectionCode.invalidTarget);
        }
      case MiracleTarget.none:
        break;
    }

    _spendKut(state.current, def.kutCost);
    side.usedMiracles[m.miracle] = state.round;

    final seal = side.effectOf(SideEffectKind.sealed);
    if (seal != null) {
      side.effects.remove(seal);
      _events.add(MiracleCast(state.current, m.miracle, sealedBy: seal.source));
      _payBedelOnly(m.miracle, target);
      return null;
    }

    _events.add(MiracleCast(state.current, m.miracle));
    final id = m.miracle.name;
    switch (m.miracle) {
      case MiracleId.kargasa:
        _kargasa();
        _kargasaBedel();
      case MiracleId.olumCagrisi:
        final victims = enemies
            .where(
              (e) =>
                  e.hpRatio < MiracleRules.olumCagrisiThreshold &&
                  !e.def.isBoss,
            )
            .toList();
        for (final v in victims) {
          _kill(v);
          _gainKut(state.current, Rules.kutPerKill);
        }
        _olumCagrisiBedel(victims.length);
      case MiracleId.kanBedeli:
        final victim = target!;
        final blood = victim.hp;
        final attackGift =
            (victim.stats.attack * MiracleRules.kanBedeliAttackShare).round();
        victim.sacrificed = true;
        _kill(victim, sacrificed: true);
        final others = _sortedField(state.current).toList();
        if (others.isNotEmpty) {
          final share = blood ~/ others.length;
          for (final o in others) {
            _heal(o, share, by: victim.id, cause: MiracleId.kanBedeli.name);
            o.flatAttackBonus += attackGift;
            o.flatAttackBy[victim.id] =
                (o.flatAttackBy[victim.id] ?? 0) + attackGift;
          }
        }
      case MiracleId.akSu:
        for (final a in allies) {
          _heal(
            a,
            (a.maxHp * MiracleRules.akSuHeal).round(),
            cause: MiracleId.akSu.name,
          );
          a.statuses.removeWhere((s) => !s.isPositive);
        }
      case MiracleId.akOrtu:
        for (final a in allies) {
          a.statuses.add(
            Status(
              kind: StatusKind.damageReduction,
              value: MiracleRules.akOrtuReduction,
              ticksLeft: MiracleRules.akOrtuSira,
              tickOn: state.current.other,
              source: id,
              sourceSide: state.current,
            ),
          );
          _events.add(StatusApplied(a.id, StatusKind.damageReduction, id));
        }
      case MiracleId.yazgiBukumu:
        _rewind(state.current);
      case MiracleId.toprakMuhru:
        _addSideEffect(
          state.current.other,
          SideEffectKind.sealed,
          MiracleRules.toprakMuhruRounds,
          id,
        );
      case MiracleId.susturanToprak:
        _addSideEffect(
          state.current.other,
          SideEffectKind.tozLock,
          MiracleRules.susturanToprakRounds,
          id,
        );
      case MiracleId.kokBagi:
        target!.statuses.add(
          Status(
            kind: StatusKind.rooted,
            value: 1,
            ticksLeft: MiracleRules.kokBagiRounds,
            tickOn: target.side,
            source: id,
            sourceSide: state.current,
          ),
        );
        _events.add(StatusApplied(target.id, StatusKind.rooted, id));
    }
    return null;
  }

  /// Rakibin sahasındaki kahramanlar biri kalana dek birbirine saldırır.
  void _kargasa() {
    final enemySide = state.current.other;
    var guard = 0;
    while (_sortedField(enemySide).length >= 2 && guard++ < 1000) {
      final order = _sortedField(enemySide).toList();
      _shuffle(order);
      for (final attacker in order) {
        if (!attacker.isAlive) continue;
        final others = _sortedField(
          enemySide,
        ).where((x) => x.id != attacker.id).toList();
        if (others.isEmpty) break;
        final target = others[state.rng.nextInt(others.length)];
        _hit(attacker, target, cause: MiracleId.kargasa.name, grantsKut: false);
      }
    }
  }

  /// Kargaşa'nın bedeli: kendi takımında olumlu geçici etkiler silinir,
  /// kahraman pasifleri savaş sonuna dek söner.
  void _kargasaBedel() {
    final side = state.active;
    for (final u in side.units) {
      u.statuses.removeWhere((s) => s.isPositive);
    }
    side.passivesSuppressed = true;
    _events.add(BuffsWiped(state.current));
  }

  void _olumCagrisiBedel(int kills) {
    if (kills == 0) return;
    for (final a in _sortedField(state.current)) {
      final loss = (a.maxHp * MiracleRules.olumCagrisiCostPerKill * kills)
          .round();
      final newHp = (a.hp - loss).clamp(1, a.maxHp);
      final lost = a.hp - newHp;
      a.hp = newHp;
      if (lost > 0) {
        _events.add(HpLost(a.id, lost, MiracleId.olumCagrisi.name));
      }
    }
  }

  /// Mühüre çarpan mucize: etki yok, bedel yine ödenir.
  void _payBedelOnly(MiracleId id, Unit? target) {
    switch (id) {
      case MiracleId.kargasa:
        _kargasaBedel();
      case MiracleId.kanBedeli:
        target!.sacrificed = true;
        _kill(target, sacrificed: true);
      default:
        break;
    }
  }

  /// Yazgı Bükümü: kendi takımı 3 tur önceki hâline döner, ölüler dirilir.
  /// Kademe, Kut, Töz beklemeleri ve mucizeler geri sarılmaz.
  void _rewind(Side side) {
    final current = state.sideOf(side);
    final mySiras =
        state.snapshots.keys
            .where((s) => state.snapshots[s]!.side == side)
            .toList()
          ..sort();
    final wanted = state.sira - 2 * MiracleRules.yazgiBukumuRounds;
    final key = mySiras.lastWhere(
      (s) => s <= wanted,
      orElse: () => mySiras.first,
    );
    final snap = state.snapshots[key]!;

    final restored = <Unit>[];
    for (final old in snap.units) {
      final u = current.units.firstWhere((x) => x.id == old.id);
      if (u.banished) continue;
      final wasDead = !u.isAlive;
      u.location = old.location;
      u.slot = old.slot;
      u.sacrificed = old.sacrificed;
      u.statuses
        ..clear()
        ..addAll(old.statuses.map((s) => s.copy()));
      u.hp = u.isAlive ? (u.maxHp * old.hpRatio).round().clamp(1, u.maxHp) : 0;
      if (wasDead && u.isAlive) u.attackedThisSira = true;
      restored.add(u);
    }
    // Senaryoyla sonradan gelen kahramanlar anlık görüntüde yoktur; aynı
    // yuvaya düşen olursa geri dönen kahraman yedeğe geçer.
    for (final u in restored.where((x) => x.onField)) {
      final clash = current.units.any(
        (o) =>
            o.id != u.id &&
            o.onField &&
            o.slot == u.slot &&
            !restored.contains(o),
      );
      if (clash) {
        u.location = UnitLocation.bench;
        u.slot = null;
      }
    }
    // Geri dönen düşmüşler, yuvası artık dolu ise sahadan kalkar.
    for (final u in current.units) {
      if (u.location == UnitLocation.dead &&
          u.slot != null &&
          current.atSlot(u.slot!) != null) {
        u.slot = null;
      }
    }
    _events.add(SideRewound(side, key));
  }

  void _addSideEffect(Side on, SideEffectKind kind, int ticks, String source) {
    final s = state.sideOf(on);
    s.effects.removeWhere((e) => e.kind == kind);
    s.effects.add(SideEffect(kind: kind, ticksLeft: ticks, source: source));
    _events.add(SideEffectApplied(on, kind, source));
  }

  // ---------------------------------------------------------------------
  // Hasar

  /// Bir vuruşu çözer: ıska, kritik, hasar, ölüm ve öldürme Kut'u.
  void _hit(
    Unit attacker,
    Unit target, {
    double multiplier = 1,
    bool ignoreDefense = false,
    bool redirected = false,
    String? cause,
    bool grantsKut = true,
  }) {
    var miss = state.rng.chance(Rules.baseMissChance);
    // Iskanın nedeni: sıradan ıskada null.
    BattleRule? missRule;
    final blind = attacker.statusOf(StatusKind.blinded);
    if (!miss && blind != null && target.side != attacker.side) {
      miss = state.rng.chance(blind.value);
      if (miss) missRule = BattleRule.blindMiss;
    }
    if (!miss && target.side != attacker.side) {
      final p = target.def.passive;
      if (p?.kind == PassiveKind.evade &&
          !state.sideOf(target.side).passivesSuppressed) {
        miss = state.rng.chance(p!.valuesFor(target.tier)[0]);
        if (miss) missRule = BattleRule.evade;
      }
      if (!miss && target.gear.evade > 0) {
        miss = state.rng.chance(target.gear.evade);
        if (miss) missRule = BattleRule.gearEvade;
      }
    }
    if (miss) {
      _events.add(
        DamageDealt(
          sourceId: attacker.id,
          targetId: target.id,
          amount: 0,
          crit: false,
          miss: true,
          redirected: redirected,
          cause: cause,
        ),
      );
      if (missRule == BattleRule.blindMiss) {
        _tell(missRule!, attacker, target: target);
      } else if (missRule != null) {
        _tell(missRule, target, target: attacker);
      }
      return;
    }
    final shadow = attacker.statusOf(StatusKind.shadowed)?.value ?? 0;
    var crit = state.rng.chance(
      (attacker.side == gentleman
              ? Rules.gentlemanCritChance
              : Rules.baseCritChance) +
          shadow +
          (target.side != attacker.side ? attacker.gear.critBonus : 0),
    );
    final sure = attacker.statusOf(StatusKind.sureCrit);
    if (sure != null && target.side != attacker.side) {
      crit = true;
      attacker.statuses.remove(sure);
      if (sure.value > 1) attacker.statuses.add(sure.withValue(sure.value - 1));
    }
    final timed = crit && target.side != attacker.side ? _critPercent : null;
    final critMultiplier = timed == null ? Rules.critMultiplier : timed / 100;
    var amount = damageOf(
      attacker,
      target,
      multiplier: multiplier,
      ignoreDefense: ignoreDefense,
      crit: crit,
      critMultiplier: critMultiplier,
    );
    final told = target.side == attacker.side
        ? const <RuleTriggered>[]
        : _hitRules(attacker, target, ignoreDefense, crit);
    if (target.side != attacker.side) {
      if (target.def.passive?.kind == PassiveKind.firstHitReduction) {
        target.firstHitUsedSira = state.sira;
      }
    }
    final coverer = target.side == attacker.side ? null : covererOf(target);
    var covered = 0;
    if (coverer != null) {
      covered = (amount * coverer.statusOf(StatusKind.cover)!.value).floor();
      amount -= covered;
    }
    target.hp = (target.hp - amount).clamp(0, target.maxHp);
    final warded = _wardDeath(target);
    _events.add(
      DamageDealt(
        sourceId: attacker.id,
        targetId: target.id,
        amount: amount,
        crit: crit,
        miss: false,
        redirected: redirected,
        cause: cause,
        critPercent: timed,
      ),
    );
    _events.addAll(told);
    if (warded) _tell(BattleRule.deathWard, target);
    if (target.side != attacker.side) {
      if (target.hitBySira != state.sira) {
        target
          ..hitBySira = state.sira
          ..hitBy.clear();
      }
      if (!target.hitBy.contains(attacker.id)) target.hitBy.add(attacker.id);
      _curse(attacker, target);
      _creditSupport(attacker, amount);
      _creditDefense(
        attacker,
        target,
        amount,
        multiplier: multiplier,
        ignoreDefense: ignoreDefense,
        crit: crit,
        critMultiplier: critMultiplier,
      );
    }
    if (target.hp == 0) {
      _kill(target);
      if (grantsKut && target.side != attacker.side) {
        _gainKut(attacker.side, Rules.kutPerKill);
        _onKill(attacker);
      }
    }
    _reflect(attacker, target, amount);
    _counter(attacker, target);
    if (coverer != null && covered > 0 && coverer.isAlive) {
      _takeCover(attacker, coverer, target, covered);
    }
  }

  /// Dip Akıntısı: kenardaki düşman sahaya döner. Boş yer yoksa en son
  /// sürülen düşman yedeğe geçer (dinlenmeye değil; istediğinde sürülür).
  void _pullBack(Unit target) {
    final enemy = state.sideOf(target.side);
    int? slot;
    for (var i = 0; i < Rules.fieldSlots; i++) {
      if (enemy.atSlot(i) == null) {
        slot = i;
        break;
      }
    }
    if (slot == null) {
      Unit? latest;
      for (final x in _sortedField(target.side)) {
        if (latest == null ||
            (x.deployedOnSira ?? -1) > (latest.deployedOnSira ?? -1)) {
          latest = x;
        }
      }
      slot = latest!.slot!;
      latest
        ..location = UnitLocation.bench
        ..slot = null
        ..statuses.clear();
      _events.add(UnitWithdrawn(latest.id));
    }
    target.restedSira = 0;
    _deployUnit(target, slot);
  }

  /// Yedi Ağız: [target]'ın sahasında karşı vuruş hazırlayan dost, vurana
  /// karşılık verir (rastgelesiz, kritiksiz).
  void _counter(Unit attacker, Unit target) {
    if (target.side == attacker.side || !attacker.isAlive) return;
    for (final x in _sortedField(target.side)) {
      final st = x.statusOf(StatusKind.counter);
      if (st == null || !x.isAlive) continue;
      final amount = damageOf(x, attacker, multiplier: st.value);
      attacker.hp = (attacker.hp - amount).clamp(0, attacker.maxHp);
      final warded = _wardDeath(attacker);
      _events.add(
        DamageDealt(
          sourceId: x.id,
          targetId: attacker.id,
          amount: amount,
          crit: false,
          miss: false,
          cause: st.source,
        ),
      );
      _tell(BattleRule.counter, x, target: attacker);
      if (warded) _tell(BattleRule.deathWard, attacker);
      if (attacker.hp == 0) {
        _kill(attacker);
        _gainKut(x.side, Rules.kutPerKill);
        return;
      }
    }
  }

  /// Kesilen Baş: eşik altına ilk düşüşte dostlar kalıcı saldırı kazanır.
  void _checkHeadsLost() {
    for (final side in Side.values) {
      for (final u in _sortedField(side)) {
        final p = u.def.passive;
        if (p?.kind != PassiveKind.woundRage || !u.isAlive) continue;
        final crossed = Rules.headThresholds.where((t) => u.hpRatio < t).length;
        while (u.headsLost < crossed) {
          u.headsLost += 1;
          if (state.sideOf(side).passivesSuppressed) continue;
          for (final a in _sortedField(side)) {
            if (a.id == u.id) continue;
            a.statuses.add(
              Status(
                kind: StatusKind.attackBuff,
                value: p!.valuesFor(u.tier)[0],
                ticksLeft: 1 << 20,
                tickOn: side,
                source: p.id,
                sourceSide: side,
                sourceUnitId: u.id,
              ),
            );
            _events.add(StatusApplied(a.id, StatusKind.attackBuff, p.id));
          }
          _tell(
            BattleRule.headLost,
            u,
            value: p!.valuesFor(u.tier)[0],
            count: u.headsLost,
          );
        }
      }
    }
  }

  /// Kırk Gün: lanet halesi olan kahramanı vuran düşman lanetlenir.
  void _curse(Unit attacker, Unit target) {
    final aura = target.statusOf(StatusKind.curseAura);
    if (aura == null) return;
    var sira = 3;
    for (final t in [target.def.toz1, target.def.toz2, target.gear.manual]) {
      for (final e in t?.effects ?? const <TozEffect>[]) {
        if (e is TozCurse) sira = e.curseSira;
      }
    }
    attacker.statuses
      ..removeWhere((st) => st.kind == StatusKind.cursed)
      ..add(
        Status(
          kind: StatusKind.cursed,
          value: aura.value,
          ticksLeft: sira,
          tickOn: attacker.side,
          source: aura.source,
          sourceSide: target.side,
          sourceUnitId: target.id,
        ),
      );
    _events.add(StatusApplied(attacker.id, StatusKind.cursed, aura.source));
  }

  /// Binicisini Kurtarır: ölümcül vuruşu bir kez 1 canla atlatır.
  bool _wardDeath(Unit u) {
    if (u.hp > 0) return false;
    final ward = u.statusOf(StatusKind.deathWard);
    if (ward == null) return false;
    u.statuses.remove(ward);
    u.hp = 1;
    return true;
  }

  /// Mağara Ağzı: [target]'ın sahasında vuruşun bir kısmını üstlenen dost.
  Unit? covererOf(Unit target) {
    for (final x in _sortedField(target.side)) {
      if (x.id != target.id && x.statusOf(StatusKind.cover) != null) return x;
    }
    return null;
  }

  /// Üstlenilen hasar örtene geçer; Savunma katkısı olarak yazılır.
  void _takeCover(Unit attacker, Unit coverer, Unit target, int amount) {
    final source = coverer.statusOf(StatusKind.cover)!.source;
    coverer.hp = (coverer.hp - amount).clamp(0, coverer.maxHp);
    final warded = _wardDeath(coverer);
    _events.add(
      DamageDealt(
        sourceId: attacker.id,
        targetId: coverer.id,
        amount: amount,
        crit: false,
        miss: false,
        cause: source,
      ),
    );
    _events.add(
      ContributionEarned(
        coverer.id,
        ContributionKind.defense,
        amount,
        forUnitId: target.id,
        cause: source,
      ),
    );
    _tell(BattleRule.cover, coverer, target: target);
    if (warded) _tell(BattleRule.deathWard, coverer);
    if (coverer.hp == 0) {
      _kill(coverer);
      _gainKut(attacker.side, Rules.kutPerKill);
      _onKill(attacker);
    }
  }

  /// Destek katkısı: vuruştaki ek saldırının payı, onu veren dosta yazılır
  /// (vuran tüm hasarı zaten alır; Murat 17 Ara: ikisi de puan alır). Kendi
  /// kendine verilen güç (Uluma'nın kendisi, Gözü kara) yazılmaz.
  void _creditSupport(Unit attacker, int amount) {
    final total = effectiveAttack(attacker);
    if (total <= 0) return;
    for (final (by, added, cause) in _attackParts(attacker)) {
      if (by == attacker.id || added <= 0) continue;
      final share = (amount * added / total).floor();
      if (share <= 0) continue;
      _events.add(
        ContributionEarned(
          by,
          ContributionKind.support,
          share,
          forUnitId: attacker.id,
          cause: cause,
        ),
      );
    }
  }

  /// [effectiveAttack]'ın dostlardan gelen parçaları: (veren, eklenen
  /// saldırı, sebep).
  List<(String, double, String)> _attackParts(Unit u) {
    final base = u.stats.attack + u.flatAttackBonus;
    final parts = <(String, double, String)>[];
    var pct = 0.0;
    for (final s in u.statuses) {
      if (s.kind != StatusKind.attackBuff) continue;
      final v = s.valueFor(u.hpRatio);
      pct += v;
      if (s.sourceUnitId case final by?) parts.add((by, base * v, s.source));
    }
    final side = state.sideOf(u.side);
    final allies = _sortedField(u.side).where((x) => x.id != u.id);
    if (!side.passivesSuppressed) {
      for (final ally in allies) {
        final p = ally.def.passive;
        if (p?.kind != PassiveKind.allyAttackAura) continue;
        final v = p!.valuesFor(ally.tier);
        final add = u.hpRatio < p.threshold ? v[1] : v[0];
        pct += add;
        parts.add((ally.id, base * add, 'aura'));
      }
    }
    final feeders = feedersOf(u);
    if (feeders.isNotEmpty) {
      pct += Rules.elementFeedBonus;
      // Besleme bir kez sayılır; birden çok besleyen varsa paylaşırlar.
      for (final f in feeders) {
        parts.add((
          f.id,
          base * Rules.elementFeedBonus / feeders.length,
          'besleme',
        ));
      }
    }
    for (final e in u.flatAttackBy.entries) {
      parts.add((e.key, e.value * (1 + pct), MiracleId.kanBedeli.name));
    }
    return parts;
  }

  /// Savunma katkısı: hasar azaltmayla önlenen kısım azaltmayı veren dosta
  /// (Töz'le kendine de olsa), alayla üstüne çekilen hasar alay edene yazılır.
  void _creditDefense(
    Unit attacker,
    Unit target,
    int amount, {
    required double multiplier,
    required bool ignoreDefense,
    required bool crit,
    required double critMultiplier,
  }) {
    Status? best;
    for (final s in target.statuses) {
      if (s.kind == StatusKind.damageReduction &&
          (best == null || s.value > best.value)) {
        best = s;
      }
    }
    if (best?.sourceUnitId case final by?) {
      final raw = damageOf(
        attacker,
        target,
        multiplier: multiplier,
        ignoreDefense: ignoreDefense,
        crit: crit,
        critMultiplier: critMultiplier,
        applyReduction: false,
      );
      final prevented = raw - amount;
      if (prevented > 0) {
        _events.add(
          ContributionEarned(
            by,
            ContributionKind.defense,
            prevented,
            forUnitId: target.id,
            cause: best!.source,
          ),
        );
      }
    }
    final taunt = target.statusOf(StatusKind.taunt);
    if (taunt != null) {
      _events.add(
        ContributionEarned(
          taunt.sourceUnitId ?? target.id,
          ContributionKind.defense,
          amount,
          forUnitId: target.id,
          cause: 'taunt',
        ),
      );
    }
  }

  /// Börü Yüreği: vuran düşman verdiği hasarın bir kısmını kendisi alır.
  /// Yansıyan hasar yeniden yansımaz; öldürürse Kut yansıtan tarafa gider.
  void _reflect(Unit attacker, Unit target, int amount) {
    if (target.side == attacker.side || !attacker.isAlive) return;
    var ratio = 0.0;
    for (final s in target.statuses) {
      if (s.kind == StatusKind.reflect && s.value > ratio) ratio = s.value;
    }
    if (ratio == 0) return;
    final back = (amount * ratio).floor().clamp(1, 1 << 30);
    attacker.hp = (attacker.hp - back).clamp(0, attacker.maxHp);
    _events.add(
      DamageDealt(
        sourceId: target.id,
        targetId: attacker.id,
        amount: back,
        crit: false,
        miss: false,
        cause: 'yansima',
      ),
    );
    _tell(BattleRule.reflect, target, target: attacker, value: ratio);
    if (attacker.hp == 0) {
      _kill(attacker);
      _gainKut(target.side, Rules.kutPerKill);
    }
  }

  /// Rakipte saldırıyı üstüne çeken canlı bir kahraman varsa yalnız o
  /// hedeflenebilir.
  bool _tauntAllows(Unit target, Unit attacker) {
    final lasso = attacker.statusOf(StatusKind.lassoed);
    if (lasso != null) {
      final holder = state.unitById(lasso.sourceUnitId ?? '');
      if (holder != null && holder.onField) return target.id == holder.id;
    }
    final taunters = _sortedField(
      target.side,
    ).where((x) => x.statusOf(StatusKind.taunt) != null);
    return taunters.isEmpty || taunters.any((x) => x.id == target.id);
  }

  /// Dişine Kan Değen: öldüren kahraman o sırada yeniden saldırabilir.
  void _onKill(Unit killer) {
    final p = killer.def.passive;
    if (p != null &&
        p.kind == PassiveKind.killReward &&
        !state.sideOf(killer.side).passivesSuppressed) {
      final v = p.valuesFor(killer.tier);
      _gainKut(killer.side, v[0].round());
      _tell(BattleRule.killReward, killer, count: v[0].round(), value: v[1]);
      if (v[1] > 0 && killer.isAlive) {
        _heal(
          killer,
          (killer.maxHp * v[1]).round(),
          by: killer.id,
          cause: p.id,
        );
      }
      return;
    }
    if (p != null &&
        p.kind == PassiveKind.killStack &&
        killer.killStacks < Rules.killStackMax) {
      killer.killStacks += 1;
      if (!state.sideOf(killer.side).passivesSuppressed) {
        _tell(
          BattleRule.killStack,
          killer,
          value: killer.killStacks * p.valuesFor(killer.tier)[0],
          count: killer.killStacks,
        );
      }
      return;
    }
    if (p == null || p.kind != PassiveKind.extraAttackOnKill) return;
    if (state.sideOf(killer.side).passivesSuppressed) return;
    if (killer.side != state.current || !killer.onField) return;
    final chain = p.valuesFor(killer.tier)[1] >= 1;
    if (!chain && killer.bonusAttacksThisSira > 0) return;
    killer.attackedThisSira = false;
    killer.bonusAttackPending = true;
    _tell(BattleRule.bloodFang, killer, value: p.valuesFor(killer.tier)[0]);
  }

  /// Rastgelelik olmadan hasar hesabı (arayüz önizlemesi için de kullanılır).
  int damageOf(
    Unit attacker,
    Unit target, {
    double multiplier = 1,
    bool ignoreDefense = false,
    bool crit = false,
    double critMultiplier = Rules.critMultiplier,
    bool applyReduction = true,
    List<DamageFactor>? trace,
  }) {
    // [trace] verilirse hesaba giren her çarpan sırayla yazılır (arayüzdeki
    // hasar dökümü); hesabı değiştirmez.
    void rule(BattleRule r, double factor) =>
        trace?.add(DamageFactor(DamageFactorKind.rule, factor, rule: r));
    void status(Status s, double factor) => trace?.add(
      DamageFactor(
        DamageFactorKind.status,
        factor,
        status: s.kind,
        source: s.source,
      ),
    );
    var dmg = effectiveAttack(attacker, trace: trace) * multiplier;
    if (!ignoreDefense) {
      final def = effectiveDefense(target, attacker);
      dmg *= 100 / (100 + def);
      trace?.add(
        DamageFactor(DamageFactorKind.defense, 100 / (100 + def), amount: def),
      );
      if (target.def.team == Team.gok && attacker.hp < target.hp) {
        trace?.add(
          const DamageFactor(
            DamageFactorKind.defenseNote,
            1 - Rules.gokKibirDefensePenalty,
            rule: BattleRule.kibir,
          ),
        );
      }
    }
    final element = elementMultiplier(attacker.def.element, target.def.element);
    dmg *= element;
    if (element != 1) {
      trace?.add(DamageFactor(DamageFactorKind.element, element));
    }
    if (crit) {
      dmg *= 1 + (critMultiplier - 1) * (1 - critDampenOf(target));
    }
    for (final s in target.statuses) {
      if (s.kind == StatusKind.marked && s.sourceSide == attacker.side) {
        dmg *= 1 + s.value;
        status(s, 1 + s.value);
        break;
      }
    }
    final pack = packHuntOf(attacker, target);
    if (pack > 0) {
      dmg *= 1 + pack;
      rule(BattleRule.packHunt, 1 + pack);
    }
    if (target.def.team == Team.yer) {
      dmg *= 1 - Rules.yerTevazuReduction;
      rule(BattleRule.tevazu, 1 - Rules.yerTevazuReduction);
    }
    if (attacker.side != target.side) {
      final own = kutPowerOf(attacker.side);
      final foe = kutPowerOf(target.side);
      dmg *= 1 + own;
      dmg *= 1 - foe;
      if (own > 0) {
        trace?.add(
          DamageFactor(
            DamageFactorKind.attackerKut,
            1 + own,
            amount: state.sideOf(attacker.side).kut.toDouble(),
          ),
        );
      }
      if (foe > 0) {
        trace?.add(
          DamageFactor(
            DamageFactorKind.targetKut,
            1 - foe,
            amount: state.sideOf(target.side).kut.toDouble(),
          ),
        );
      }
    }
    Status? reducer;
    var reduction = 0.0;
    for (final s in target.statuses) {
      if (s.kind == StatusKind.damageReduction && s.value > reduction) {
        reduction = s.value;
        reducer = s;
      }
    }
    if (applyReduction) {
      dmg *= 1 - reduction;
      if (reducer != null) status(reducer, 1 - reduction);
      final moon = fullMoonGuardOf(target);
      dmg *= 1 - moon;
      if (moon > 0) rule(BattleRule.fullMoon, 1 - moon);
      final first = firstHitReductionOf(attacker, target, crit: crit);
      dmg *= 1 - first;
      if (first > 0) rule(BattleRule.firstHit, 1 - first);
      if (attacker.side != target.side) {
        final g = target.gear.damageTaken;
        dmg *= 1 - g;
        if (g != 0) {
          trace?.add(DamageFactor(DamageFactorKind.gear, 1 - g));
        }
      }
      final tp = target.def.passive;
      if (tp?.kind == PassiveKind.sizeShift &&
          !state.sideOf(target.side).passivesSuppressed &&
          target.hpRatio <= Rules.sizeShiftThreshold) {
        final v = tp!.valuesFor(target.tier)[1];
        dmg *= 1 - v;
        rule(BattleRule.barkSkin, 1 - v);
      }
    }
    return dmg.floor().clamp(1, 1 << 30);
  }

  /// Sürü: [target]'a bu sıra başka bir dost vurduysa hasar artışı, yoksa 0.
  double packHuntOf(Unit attacker, Unit target) {
    final ap = attacker.def.passive;
    if (ap?.kind == PassiveKind.packHunt &&
        !state.sideOf(attacker.side).passivesSuppressed &&
        target.side != attacker.side &&
        target.hitBySira == state.sira &&
        target.hitBy.any((id) => id != attacker.id)) {
      return ap!.valuesFor(attacker.tier)[0];
    }
    return 0;
  }

  /// Elde tutulan Kut'un gücü: düşmana hasar artışı ve düşmandan hasar
  /// azaltması oranı.
  double kutPowerOf(Side side) =>
      kutBonuses ? state.sideOf(side).kut * Rules.kutPowerPerKut : 0;

  /// Dolunay turu mu (arenanın ortak ay döngüsü).
  bool get isFullMoon => state.round % Rules.moonCycle == 0;

  /// Dolunay: [target]'ın sahasındaki en güçlü dolunay koruması.
  double fullMoonGuardOf(Unit target) {
    if (!isFullMoon || state.sideOf(target.side).passivesSuppressed) return 0;
    var best = 0.0;
    for (final x in _sortedField(target.side)) {
      final p = x.def.passive;
      if (p?.kind != PassiveKind.fullMoonGuard) continue;
      final v = p!.valuesFor(x.tier)[0];
      if (v > best) best = v;
    }
    return best;
  }

  /// Peri Yüzüğü: rakibin bu sırasında düşmandan gelen ilk kritik olmayan
  /// vuruşun azaltması; işlemiyorsa 0.
  double firstHitReductionOf(Unit attacker, Unit target, {bool crit = false}) {
    final p = target.def.passive;
    if (p == null || p.kind != PassiveKind.firstHitReduction) return 0;
    if (crit || attacker.side == target.side) return 0;
    if (target.firstHitUsedSira == state.sira) return 0;
    if (state.sideOf(target.side).passivesSuppressed) return 0;
    return p.valuesFor(target.tier)[0];
  }

  /// Dalga Yatıştıran: [target]'ın sahasındaki en güçlü kritik yatıştırma.
  double critDampenOf(Unit target) {
    if (state.sideOf(target.side).passivesSuppressed) return 0;
    var best = 0.0;
    for (final x in _sortedField(target.side)) {
      final p = x.def.passive;
      if (p?.kind != PassiveKind.critDampen) continue;
      final v = p!.valuesFor(x.tier)[0];
      if (v > best) best = v;
    }
    return best;
  }

  double effectiveAttack(Unit u, {List<DamageFactor>? trace}) {
    final base = u.stats.attack + u.flatAttackBonus;
    trace?.add(
      DamageFactor(DamageFactorKind.attack, 1, amount: base.toDouble()),
    );
    // Saldırı artışları toplanır; dökümde her biri kendi payıyla görünür.
    void add(double v, {BattleRule? rule, Status? status}) {
      if (v == 0) return;
      trace?.add(
        DamageFactor(
          DamageFactorKind.attackBonus,
          v,
          rule: rule,
          status: status?.kind,
          source: status?.source,
        ),
      );
    }

    var pct = 0.0;
    for (final s in u.statuses) {
      if (s.kind == StatusKind.attackBuff) {
        pct += s.valueFor(u.hpRatio);
        add(s.valueFor(u.hpRatio), status: s);
      }
      if (s.kind == StatusKind.cursed) {
        pct -= s.value;
        add(-s.value, status: s);
      }
    }
    if (u.def.team == Team.yeralti && u.hpRatio < Rules.yeraltiLowHpThreshold) {
      pct += Rules.yeraltiGozuKaraBonus;
      add(Rules.yeraltiGozuKaraBonus, rule: BattleRule.gozuKara);
    }
    final side = state.sideOf(u.side);
    final own = u.def.passive;
    if (own?.kind == PassiveKind.sizeShift &&
        !side.passivesSuppressed &&
        u.hpRatio > Rules.sizeShiftThreshold) {
      pct += own!.valuesFor(u.tier)[0];
      add(own.valuesFor(u.tier)[0], rule: BattleRule.treeTall);
    }
    if (own?.kind == PassiveKind.killStack && !side.passivesSuppressed) {
      pct += u.killStacks * own!.valuesFor(u.tier)[0];
      add(u.killStacks * own.valuesFor(u.tier)[0], rule: BattleRule.killStack);
    }
    final allies = _sortedField(u.side).where((x) => x.id != u.id);
    if (!side.passivesSuppressed) {
      for (final ally in allies) {
        final p = ally.def.passive;
        if (p == null) continue;
        switch (p.kind) {
          case PassiveKind.allyAttackAura:
            final v = p.valuesFor(ally.tier);
            pct += u.hpRatio < p.threshold ? v[1] : v[0];
            add(
              u.hpRatio < p.threshold ? v[1] : v[0],
              rule: BattleRule.attackAura,
            );
          case PassiveKind.extraAttackOnKill:
          case PassiveKind.firstHitReduction:
          case PassiveKind.allyDefenseAura:
          case PassiveKind.healLowestAlly:
          case PassiveKind.sizeShift:
          case PassiveKind.killReward:
          case PassiveKind.evade:
          case PassiveKind.critAura:
          case PassiveKind.regenLost:
          case PassiveKind.critDampen:
          case PassiveKind.killStack:
          case PassiveKind.woundRage:
          case PassiveKind.rebirth:
          case PassiveKind.fullMoonGuard:
          case PassiveKind.healCut:
          case PassiveKind.packHunt:
          case PassiveKind.guardLowest:
          case PassiveKind.soulHarvest:
            break;
        }
      }
    }
    if (feedersOf(u).isNotEmpty) {
      pct += Rules.elementFeedBonus;
      add(Rules.elementFeedBonus, rule: BattleRule.feed);
    }
    return base * (1 + pct);
  }

  /// [u]'yu element döngüsünde besleyen dostlar: sahadakiler ve yedekte
  /// sahaya sürülebilir olanlar (Murat 17 Ara: yedekler de sinerji verir).
  /// Ölüler, dinlenmesi bitmemiş çekilenler ve sürgün edilenler sayılmaz.
  List<Unit> feedersOf(Unit u) => [
    for (final a in [
      ..._sortedField(u.side),
      ...state.sideOf(u.side).deployable,
    ])
      if (a.id != u.id && elementFeeds[a.def.element] == u.def.element) a,
  ];

  double effectiveDefense(Unit target, Unit attacker) {
    var def = target.stats.defense.toDouble();
    var bonus = 0.0;
    for (final s in target.statuses) {
      if (s.kind == StatusKind.defenseBuff && s.value > bonus) bonus = s.value;
    }
    if (!state.sideOf(target.side).passivesSuppressed) {
      for (final ally in _sortedField(target.side)) {
        final p = ally.def.passive;
        if (p?.kind == PassiveKind.allyDefenseAura) {
          bonus += p!.valuesFor(ally.tier)[0];
        }
      }
    }
    for (final s in target.statuses) {
      if (s.kind == StatusKind.defenseDown) bonus -= s.value;
    }
    def *= 1 + bonus;
    if (target.def.team == Team.gok && attacker.hp < target.hp) {
      def *= 1 - Rules.gokKibirDefensePenalty;
    }
    return def;
  }

  static double elementMultiplier(HeroElement attacker, HeroElement defender) {
    if (elementBeats[attacker] == defender) return Rules.elementStrong;
    if (elementBeats[defender] == attacker) return Rules.elementWeak;
    return 1;
  }

  // ---------------------------------------------------------------------
  // Sıra akışı

  List<BattleEvent> _startSira() {
    final side = state.active;
    if (kutBonuses && side.kut >= Rules.kutInterestThreshold) {
      final before = side.kut;
      _gainKut(state.current, Rules.kutInterest);
      if (side.kut > before) {
        _events.add(
          RuleTriggered(
            BattleRule.kutInterest,
            state.current,
            count: Rules.kutInterest,
          ),
        );
      }
    }
    _gainKut(state.current, Rules.kutPerSira);
    for (final u in side.units) {
      u.attackedThisSira = false;
      u.bonusAttackPending = false;
      u.bonusAttacksThisSira = 0;
      for (var i = 0; i < u.tozCooldowns.length; i++) {
        if (u.tozCooldowns[i] > 0) u.tozCooldowns[i] -= 1;
      }
      if (u.location == UnitLocation.withdrawn && !u.banished) {
        u.restedSira += 1;
        _heal(u, (u.maxHp * Rules.restHealPercent).round(), cause: 'rest');
        if (u.restedSira == Rules.restSiraToReturn && u.deployable) {
          _tell(BattleRule.rested, u);
        }
      }
    }
    _rebirths();
    _tickRegen();
    _tickPoison();
    _healLowestAllies();
    _gearSiraHeal();
    _guardLowest();
    _castShadows();
    _regenLost();
    _bossSiraStart();
    _landHeavy();
    _prepareHeavy();
    _tellRound();
    state.snapshots[state.sira] = side.copy();
    _events.insert(0, SiraStarted(state.current, state.sira, state.round));
    _afterAction();
    return List.unmodifiable(_events);
  }

  /// Küllerinden Doğuş: sırası başlayan taraftaki bekleyenler yeniden doğar;
  /// boş yer yoksa yedeğe döner.
  void _rebirths() {
    final side = state.active;
    for (final u in side.units) {
      if (!u.rebirthPending || u.location != UnitLocation.dead) continue;
      u
        ..rebirthPending = false
        ..reborn = true;
      final p = u.def.passive!;
      u.hp = (u.maxHp * p.valuesFor(u.tier)[0]).round().clamp(1, u.maxHp);
      int? slot;
      for (var i = 0; i < Rules.fieldSlots; i++) {
        if (side.atSlot(i) == null) {
          slot = i;
          break;
        }
      }
      if (slot == null) {
        u
          ..location = UnitLocation.bench
          ..slot = null;
      } else {
        _deployUnit(u, slot);
      }
      _events.add(UnitHealed(u.id, u.hp, cause: p.id));
      _tell(BattleRule.reborn, u, value: p.valuesFor(u.tier)[0]);
    }
  }

  /// Ay Işığı: sırası başlayan taraftaki iyileşme etkileri işler.
  void _tickRegen() {
    for (final u in _sortedField(state.current)) {
      final st = u.statusOf(StatusKind.regen);
      if (st == null || !u.isAlive) continue;
      _heal(
        u,
        (u.maxHp * st.value).round(),
        by: st.sourceUnitId,
        cause: st.source,
      );
    }
  }

  /// İlk Su: sırası başlayan taraftaki zehirliler hasar alır.
  void _tickPoison() {
    for (final u in _sortedField(state.current)) {
      for (final st in [...u.statuses]) {
        if (st.kind != StatusKind.poison || !u.isAlive) continue;
        final amount = (u.maxHp * st.value * _dotScale(u)).round().clamp(
          1,
          1 << 30,
        );
        u.hp = (u.hp - amount).clamp(0, u.maxHp);
        final warded = _wardDeath(u);
        _events.add(
          DamageDealt(
            sourceId: st.sourceUnitId ?? u.id,
            targetId: u.id,
            amount: amount,
            crit: false,
            miss: false,
            cause: st.source,
          ),
        );
        if (warded) _tell(BattleRule.deathWard, u);
        if (u.hp == 0) {
          _kill(u);
          if (st.sourceSide != u.side) {
            _gainKut(st.sourceSide, Rules.kutPerKill);
          }
        }
      }
    }
  }

  /// Takılı Töz (Sub: Pınar Gözü): sırası başlayan tarafta sahadaki
  /// kahraman en yüksek canının bir oranı kadar iyileşir.
  void _gearSiraHeal() {
    for (final u in _sortedField(state.current)) {
      final r = u.gear.siraHeal;
      if (r <= 0 || !u.isAlive || u.hp >= u.maxHp) continue;
      _heal(u, (u.maxHp * r).round(), by: u.id, cause: 'gear_pinar');
    }
  }

  /// Otların Dili: sırası başlayan tarafta pasifi olan her kahraman, canı
  /// oranca en düşük sahadaki dostu iyileştirir.
  void _healLowestAllies() {
    final side = state.active;
    if (side.passivesSuppressed) return;
    for (final healer in _sortedField(state.current)) {
      final p = healer.def.passive;
      if (p?.kind != PassiveKind.healLowestAlly || !healer.isAlive) continue;
      Unit? lowest;
      for (final a in _sortedField(state.current)) {
        if (a.hp >= a.maxHp) continue;
        if (lowest == null || a.hpRatio < lowest.hpRatio) lowest = a;
      }
      if (lowest == null) continue;
      _heal(
        lowest,
        (lowest.maxHp * p!.valuesFor(healer.tier)[0]).round(),
        by: healer.id,
        cause: p.id,
      );
      _tell(
        BattleRule.healLowest,
        healer,
        target: lowest,
        value: p.valuesFor(healer.tier)[0],
      );
    }
  }

  /// Yılkı Piri: sırası başlayan tarafta pasifi olan her kahraman, canı
  /// oranca en düşük dostunu rakibin sonraki sırası için korur.
  void _guardLowest() {
    if (state.active.passivesSuppressed) return;
    for (final g in _sortedField(state.current)) {
      final p = g.def.passive;
      if (p?.kind != PassiveKind.guardLowest || !g.isAlive) continue;
      Unit? lowest;
      for (final a in _sortedField(state.current)) {
        if (a.id == g.id || !a.isAlive) continue;
        if (lowest == null || a.hpRatio < lowest.hpRatio) lowest = a;
      }
      if (lowest == null) continue;
      lowest.statuses.add(
        Status(
          kind: StatusKind.damageReduction,
          value: p!.valuesFor(g.tier)[0],
          ticksLeft: 1,
          tickOn: state.current.other,
          source: p.id,
          sourceSide: state.current,
          sourceUnitId: g.id,
        ),
      );
      _events.add(StatusApplied(lowest.id, StatusKind.damageReduction, p.id));
      _tell(
        BattleRule.guardLowest,
        g,
        target: lowest,
        value: p.valuesFor(g.tier)[0],
      );
    }
  }

  /// Devlet Gölgesi: sırası başlayan tarafta pasifi olan her kahraman,
  /// sahadaki en yüksek saldırılı dostuna bu sıra ek kritik şansı verir.
  void _castShadows() {
    final side = state.active;
    if (side.passivesSuppressed) return;
    for (final caster in _sortedField(state.current)) {
      final p = caster.def.passive;
      if (p?.kind != PassiveKind.critAura || !caster.isAlive) continue;
      Unit? best;
      for (final a in _sortedField(state.current)) {
        if (a.id == caster.id || !a.isAlive) continue;
        if (best == null || effectiveAttack(a) > effectiveAttack(best)) {
          best = a;
        }
      }
      if (best == null) continue;
      best.statuses.add(
        Status(
          kind: StatusKind.shadowed,
          value: p!.valuesFor(caster.tier)[0],
          ticksLeft: 1,
          tickOn: state.current,
          source: p.id,
          sourceSide: state.current,
          sourceUnitId: caster.id,
        ),
      );
      _events.add(StatusApplied(best.id, StatusKind.shadowed, p.id));
      _tell(
        BattleRule.critAura,
        caster,
        target: best,
        value: p.valuesFor(caster.tier)[0],
      );
    }
  }

  /// Derin Su: rakip sırasında kaybedilen canın bir oranı geri gelir.
  void _regenLost() {
    final side = state.active;
    for (final u in _sortedField(state.current)) {
      final mark = u.hpAtSiraEnd;
      u.hpAtSiraEnd = null;
      final p = u.def.passive;
      if (p?.kind != PassiveKind.regenLost || side.passivesSuppressed) {
        continue;
      }
      if (mark == null || !u.isAlive || mark <= u.hp) continue;
      _heal(
        u,
        ((mark - u.hp) * p!.valuesFor(u.tier)[0]).round(),
        by: u.id,
        cause: p.id,
      );
      _tell(BattleRule.regenLost, u, value: p.valuesFor(u.tier)[0]);
    }
  }

  void _endSira() {
    final ending = state.current;
    _bossTelegraph(ending);
    for (final u in _sortedField(ending)) {
      if (u.def.passive?.kind == PassiveKind.regenLost) u.hpAtSiraEnd = u.hp;
    }
    for (final s in state.sides.values) {
      for (final u in s.units) {
        for (final st in u.statuses) {
          if (st.tickOn == ending) st.ticksLeft -= 1;
        }
        u.statuses.removeWhere((st) => st.ticksLeft <= 0);
      }
    }
    final endingSide = state.sideOf(ending);
    for (final e in endingSide.effects) {
      e.ticksLeft -= 1;
    }
    endingSide.effects.removeWhere((e) => e.ticksLeft <= 0);

    if (ending != state.firstSide) {
      if (state.round >= Rules.maxRounds) {
        _finish(_judgeByHp());
        return;
      }
      state.round += 1;
    }
    state.sira += 1;
    state.current = ending.other;
    _startSira();
  }

  BattleOutcome _judgeByHp() {
    double pct(Side s) {
      // Sahada düşmüşler de 0 canla sayılır: ölüm oranı yükseltmesin.
      final f = state.sideOf(s).fieldWithFallen.toList();
      final max = f.fold<int>(0, (a, u) => a + u.maxHp);
      final hp = f.fold<int>(0, (a, u) => a + u.hp);
      return max == 0 ? 0 : hp * 100 / max;
    }

    final a = pct(Side.a);
    final b = pct(Side.b);
    if ((a - b).abs() < Rules.drawMarginPercent) {
      return const BattleOutcome(
        winner: null,
        reason: OutcomeReason.roundLimit,
      );
    }
    return BattleOutcome(
      winner: a > b ? Side.a : Side.b,
      reason: OutcomeReason.roundLimit,
    );
  }

  void _afterAction() {
    if (state.isOver) return;
    _trimBossControl();
    _checkHeadsLost();
    _checkHeavyBroken();
    _runScenario();
    if (state.isOver) return;
    _announce();
    final aEmpty = state.sideOf(Side.a).field.isEmpty;
    final bEmpty = state.sideOf(Side.b).field.isEmpty;
    if (aEmpty || bEmpty) {
      _finish(
        BattleOutcome(
          winner: aEmpty && bEmpty ? null : (aEmpty ? Side.b : Side.a),
          reason: OutcomeReason.fieldCleared,
        ),
      );
    }
  }

  void _runScenario() {
    for (final ev in scenario) {
      if (state.isOver) return;
      if (state.firedScenarioEvents.contains(ev.id)) continue;
      if (!_conditionMet(ev.when)) continue;
      state.firedScenarioEvents.add(ev.id);
      String? dialogue;
      for (final out in ev.then) {
        switch (out) {
          case ShowDialogue d:
            dialogue = d.key;
          case SpawnUnit s:
            _spawn(s);
          case StrikeUnit x:
            final u = state.unitById(x.unitId);
            if (u != null && u.isAlive) {
              final lost = (u.maxHp * x.percent).round().clamp(0, u.hp - 1);
              u.hp -= lost;
              _events.add(HpLost(u.id, lost, x.cause));
            }
          case AddStatus x:
            final u = state.unitById(x.unitId);
            if (u != null && u.isAlive) {
              u.statuses.add(
                Status(
                  kind: x.kind,
                  value: x.value,
                  // Sırası sürerken verilirse bu sıra sayılmaz.
                  ticksLeft: x.ticks + (state.current == u.side ? 1 : 0),
                  tickOn: u.side,
                  source: x.source,
                  sourceSide: u.side.other,
                )..trimmed = true,
              );
              _events.add(StatusApplied(u.id, x.kind, x.source));
            }
          case ReviveFallen r:
            _reviveFallen(r);
          case BuffSide b:
            for (final u in _sortedField(b.side)) {
              u.statuses.add(
                Status(
                  kind: b.kind,
                  value: b.value,
                  ticksLeft: b.ticks + (state.current == b.side ? 1 : 0),
                  tickOn: b.side,
                  source: b.source,
                  sourceSide: b.side,
                ),
              );
              _events.add(StatusApplied(u.id, b.kind, b.source));
            }
          case EndBattle e:
            _events.add(ScenarioFired(ev.id, dialogue: dialogue));
            _finish(
              BattleOutcome(winner: e.winner, reason: OutcomeReason.scenario),
            );
            return;
        }
      }
      _events.add(ScenarioFired(ev.id, dialogue: dialogue));
    }
  }

  bool _conditionMet(ScenarioCondition c) => switch (c) {
    RoundReached r => state.round >= r.round,
    UnitHpBelow h => () {
      final u = state.unitById(h.unitId);
      return u != null && u.isAlive && u.hpRatio < h.ratio;
    }(),
    UnitIsDead d => () {
      final u = state.unitById(d.unitId);
      return u != null && !u.isAlive;
    }(),
    UnitReborn r => state.unitById(r.unitId)?.reborn ?? false,
    SideDeaths d =>
      state.sideOf(d.side).units.where((u) => !u.isAlive).length >= d.count,
    AnyOf a => a.conditions.any(_conditionMet),
    AllOf a => a.conditions.every(_conditionMet),
    SideUnitHpBelow h =>
      state.sideOf(h.side).units.any((u) => u.isAlive && u.hpRatio < h.ratio),
  };

  void _spawn(SpawnUnit s) {
    final side = state.sideOf(s.side);
    final id = s.unit.id ?? '${s.side.name}${side.units.length}';
    int? slot;
    if (s.slot != null && side.atSlot(s.slot!) == null) {
      slot = s.slot;
    } else {
      for (var i = 0; i < Rules.fieldSlots; i++) {
        if (side.atSlot(i) == null) {
          slot = i;
          break;
        }
      }
    }
    if (slot == null && s.force) {
      final weakest = _sortedField(s.side).toList()
        ..sort((x, y) => x.hpRatio.compareTo(y.hpRatio));
      if (weakest.isNotEmpty) {
        final w = weakest.first;
        slot = w.slot;
        w
          ..location = UnitLocation.bench
          ..slot = null;
        _events.add(UnitWithdrawn(w.id));
      }
    }
    final unit = _buildUnit(
      s.side,
      s.unit,
      id,
      slot == null ? UnitLocation.bench : UnitLocation.field,
      slot,
    );
    side.units.add(unit);
    if (slot != null) _events.add(UnitDeployed(unit.id, slot));
  }

  void _reviveFallen(ReviveFallen r) {
    final side = state.sideOf(r.side);
    for (final u in side.units.where((u) => !u.isAlive && !u.sacrificed)) {
      final slot = u.slot;
      u.hp = (u.maxHp * r.hpRatio).round().clamp(1, u.maxHp);
      if (slot != null && side.atSlot(slot) == null) {
        u.location = UnitLocation.field;
        _events.add(UnitDeployed(u.id, slot));
      } else {
        u
          ..location = UnitLocation.bench
          ..slot = null;
      }
      _events.add(UnitHealed(u.id, u.hp, cause: 'dirilis'));
    }
  }

  // ---------------------------------------------------------------------
  // Boss (Murat 20 Ara, Erlik)

  double _dotScale(Unit u) => u.def.boss?.dotScale ?? 1;

  static const _controlKinds = {
    StatusKind.rooted,
    StatusKind.confused,
    StatusKind.lassoed,
    StatusKind.blinded,
  };

  /// Saldırıyı engelleyen denetimler boss'ta [BossDef.controlTrim] sıra kısa
  /// sürer: tek saldırısı olduğundan aksi halde sırası tümden yanardı.
  void _trimBossControl() {
    for (final side in state.sides.values) {
      for (final u in side.units) {
        final boss = u.def.boss;
        if (boss == null || !u.isAlive) continue;
        for (final st in u.statuses) {
          if (st.trimmed || !_controlKinds.contains(st.kind)) continue;
          st
            ..trimmed = true
            ..ticksLeft -= boss.controlTrim;
        }
        u.statuses.removeWhere((st) => st.ticksLeft <= 0);
      }
    }
  }

  Iterable<Unit> _bosses(Side side) =>
      _sortedField(side).where((u) => u.def.isBoss);

  bool _skillDue(Unit u, BossSkill k, int sira) {
    if (k.every > 0) return sira % k.every == 0;
    return k.hpBelow > 0 &&
        !u.bossFired.contains(k.id) &&
        u.hpRatio < k.hpBelow;
  }

  /// Boss sırası başında: sersem (kök) değilse sayaç ilerler ve sırası
  /// gelen yetenekler kendiliğinden kullanılır.
  void _bossSiraStart() {
    for (final u in _bosses(state.current).toList()) {
      if (u.isRooted) continue;
      u.bossSira += 1;
      for (final k in u.def.boss!.skills) {
        if (state.isOver || !u.isAlive) return;
        if (!_skillDue(u, k, u.bossSira)) continue;
        if (k.every == 0) u.bossFired.add(k.id);
        _events.add(TozUsed(u.id, k.id));
        _bossSkill(u, k);
      }
    }
  }

  /// Boss sırası biterken, bir sonraki boss sırasında gelecek haberli
  /// ritim yetenekleri duyurulur.
  void _bossTelegraph(Side ending) {
    for (final u in _bosses(ending)) {
      for (final k in u.def.boss!.skills) {
        if (k.warn && k.every > 0 && (u.bossSira + 1) % k.every == 0) {
          _events.add(BossTelegraph(u.id, k.id));
        }
      }
    }
  }

  void _bossSkill(Unit boss, BossSkill k) {
    final foe = boss.side.other;
    final enemies = _sortedField(foe).toList();
    if (enemies.isEmpty) return;
    switch (k.kind) {
      case BossSkillKind.chain:
        final t = [...enemies]..sort((a, b) => b.hp.compareTo(a.hp));
        final target = t.first;
        for (final (kind, value) in [
          (StatusKind.held, 0.0),
          (StatusKind.defenseDown, k.values[0]),
        ]) {
          target.statuses.add(
            Status(
              kind: kind,
              value: value,
              ticksLeft: k.ticks,
              tickOn: foe,
              source: k.id,
              sourceSide: boss.side,
              sourceUnitId: boss.id,
            ),
          );
          _events.add(StatusApplied(target.id, kind, k.id));
        }
      case BossSkillKind.cauldron:
        for (final e in enemies) {
          if (!e.isAlive) continue;
          _hit(boss, e, multiplier: k.values[0], cause: k.id);
          if (!e.isAlive) continue;
          e.statuses.add(
            Status(
              kind: StatusKind.poison,
              value: k.values[1],
              ticksLeft: k.ticks,
              tickOn: foe,
              source: k.id,
              sourceSide: boss.side,
              sourceUnitId: boss.id,
            ),
          );
          _events.add(StatusApplied(e.id, StatusKind.poison, k.id));
        }
      case BossSkillKind.chaosShadow:
        if (enemies.length < 2) return;
        for (final e in enemies) {
          if (!e.isAlive) continue;
          final allies = _sortedField(foe).where((x) => x.id != e.id).toList();
          if (allies.isEmpty) break;
          final victim = allies[state.rng.nextInt(allies.length)];
          _hit(e, victim, redirected: true, cause: k.id, grantsKut: false);
        }
      case BossSkillKind.deathCall:
        final victims = enemies.where((e) => e.hpRatio < k.values[0]).toList();
        for (final v in victims) {
          _kill(v);
        }
        if (victims.isNotEmpty) {
          final lost = (boss.maxHp * k.values[1] * victims.length)
              .round()
              .clamp(0, boss.hp - 1);
          boss.hp -= lost;
          _events.add(HpLost(boss.id, lost, k.id));
        }
    }
  }

  /// Buraya İnen Benimdir: düşman düşünce sahadaki boss can toplar ve
  /// sonraki vuruşu güçlenir.
  void _soulHarvest(Unit dead) {
    for (final b in _bosses(dead.side.other)) {
      final p = b.def.passive;
      if (p?.kind != PassiveKind.soulHarvest) continue;
      if (state.sideOf(b.side).passivesSuppressed) continue;
      final v = p!.valuesFor(b.tier);
      _heal(b, (b.maxHp * v[0]).round(), by: b.id, cause: p.id);
      b.statuses.removeWhere((st) => st.kind == StatusKind.empowered);
      b.statuses.add(
        Status(
          kind: StatusKind.empowered,
          value: v[1],
          ticksLeft: 99,
          tickOn: b.side,
          source: p.id,
          sourceSide: b.side,
          sourceUnitId: b.id,
        ),
      );
      _tell(BattleRule.soulHarvest, b, value: v[1]);
    }
  }

  void _finish(BattleOutcome outcome) {
    state.outcome = outcome;
    _events.add(BattleEnded(outcome));
  }

  // ---------------------------------------------------------------------
  // Bildirimler (Murat 22 Ara: savaşta olan her şey oyuncuya söylenmeli).
  // Hepsi yalnız olay yazar; durumu, zarları ve sonucu değiştirmez.

  void _tell(
    BattleRule rule,
    Unit u, {
    Unit? target,
    double value = 0,
    int count = 0,
  }) => _events.add(
    RuleTriggered(
      rule,
      u.side,
      unitId: u.id,
      targetId: target?.id,
      value: value,
      count: count,
    ),
  );

  Unit? _fieldPassive(Side side, PassiveKind kind) {
    for (final x in _sortedField(side)) {
      if (x.def.passive?.kind == kind) return x;
    }
    return null;
  }

  /// Bu vuruşun hasarını değiştiren, hedefte görünmeyen kurallar. Vuruş
  /// işlenmeden önce hesaplanır (ilk vuruş hakkı ve sürü izi harcanmadan).
  List<RuleTriggered> _hitRules(
    Unit attacker,
    Unit target,
    bool ignoreDefense,
    bool crit,
  ) {
    RuleTriggered of(BattleRule r, Unit u, Unit other, double v) =>
        RuleTriggered(r, u.side, unitId: u.id, targetId: other.id, value: v);
    final pack = packHuntOf(attacker, target);
    final first = firstHitReductionOf(attacker, target, crit: crit);
    final dampen = crit ? critDampenOf(target) : 0.0;
    return [
      if (pack > 0) of(BattleRule.packHunt, attacker, target, pack),
      if (first > 0) of(BattleRule.firstHit, target, attacker, first),
      if (dampen > 0)
        of(
          BattleRule.critDampen,
          _fieldPassive(target.side, PassiveKind.critDampen)!,
          target,
          dampen,
        ),
      if (!ignoreDefense &&
          target.def.team == Team.gok &&
          attacker.hp < target.hp)
        of(BattleRule.kibir, target, attacker, Rules.gokKibirDefensePenalty),
      if (target.def.team == Team.yer)
        of(BattleRule.tevazu, target, attacker, Rules.yerTevazuReduction),
    ];
  }

  /// Sıra başında turla gelenler: açılan mucizeler ve son turlar.
  void _tellRound() {
    final side = state.current;
    if (miracleRoundLock &&
        state.round > 1 &&
        state.active.availableMiracles.any(
          (m) => miracleOpensAtRound(m) == state.round,
        )) {
      _events.add(
        RuleTriggered(BattleRule.miraclesOpen, side, count: state.round),
      );
    }
    if (state.round == Rules.maxRounds - 2 && side == state.firstSide) {
      _events.add(RuleTriggered(BattleRule.lastRounds, side, count: 3));
    }
  }

  /// Sahadaki [u]'nun statını ya da aldığı hasarı şu an değiştiren süren
  /// kurallar (Töz/mucize etkileri dışında; onlar [Unit.statuses]'ta).
  List<ActiveRule> activeRulesOf(Unit u) {
    if (!u.onField) return const [];
    final out = <ActiveRule>[];
    final side = state.sideOf(u.side);
    final p = u.def.passive;
    if (_justDeployedYer(u)) out.add(ActiveRule(BattleRule.agirkanli, 0, u.id));
    if (!side.passivesSuppressed) {
      if (p?.kind == PassiveKind.sizeShift) {
        final v = p!.valuesFor(u.tier);
        out.add(
          u.hpRatio > Rules.sizeShiftThreshold
              ? ActiveRule(BattleRule.treeTall, v[0], u.id)
              : ActiveRule(BattleRule.barkSkin, v[1], u.id),
        );
      }
      if (p?.kind == PassiveKind.killStack && u.killStacks > 0) {
        out.add(
          ActiveRule(
            BattleRule.killStack,
            u.killStacks * p!.valuesFor(u.tier)[0],
            u.id,
          ),
        );
      }
      for (final x in _sortedField(u.side)) {
        final xp = x.def.passive;
        if (xp?.kind == PassiveKind.allyAttackAura && x.id != u.id) {
          final v = xp!.valuesFor(x.tier);
          out.add(
            ActiveRule(
              BattleRule.attackAura,
              u.hpRatio < xp.threshold ? v[1] : v[0],
              x.id,
            ),
          );
        }
        if (xp?.kind == PassiveKind.allyDefenseAura) {
          out.add(
            ActiveRule(BattleRule.defenseAura, xp!.valuesFor(x.tier)[0], x.id),
          );
        }
      }
      final moon = fullMoonGuardOf(u);
      if (moon > 0) {
        out.add(
          ActiveRule(
            BattleRule.fullMoon,
            moon,
            _fieldPassive(u.side, PassiveKind.fullMoonGuard)!.id,
          ),
        );
      }
    }
    if (u.def.team == Team.yeralti && u.hpRatio < Rules.yeraltiLowHpThreshold) {
      out.add(
        ActiveRule(BattleRule.gozuKara, Rules.yeraltiGozuKaraBonus, u.id),
      );
    }
    final feeders = feedersOf(u);
    if (feeders.isNotEmpty) {
      out.add(
        ActiveRule(BattleRule.feed, Rules.elementFeedBonus, feeders.first.id),
      );
    }
    if (u.def.team == Team.yer) {
      out.add(ActiveRule(BattleRule.tevazu, Rules.yerTevazuReduction, u.id));
    }
    return out;
  }

  /// Süren kurallar başladıkça ve bittikçe, Kut gücü eşik geçtikçe duyurulur.
  void _announce() {
    final now = <String, (Side, String, String?, ActiveRule)>{};
    for (final side in Side.values) {
      for (final u in _sortedField(side)) {
        for (final r in activeRulesOf(u)) {
          switch (r.rule) {
            // Her vuruşta/öldürmede ayrıca söylenir.
            case BattleRule.tevazu || BattleRule.killStack:
              break;
            // Bütün takımı etkileyenler: veren kahraman başına bir kez.
            case BattleRule.attackAura ||
                BattleRule.defenseAura ||
                BattleRule.fullMoon:
              now['${r.rule.name}/${r.sourceId}'] = (side, r.sourceId, null, r);
            case BattleRule.feed:
              now['${r.rule.name}/${u.id}'] = (side, u.id, r.sourceId, r);
            default:
              now['${r.rule.name}/${u.id}'] = (side, u.id, null, r);
          }
        }
      }
    }
    for (final e in now.entries) {
      if (_announced.containsKey(e.key)) continue;
      final (side, unitId, targetId, r) = e.value;
      _events.add(
        RuleTriggered(
          r.rule,
          side,
          unitId: unitId,
          targetId: targetId,
          value: r.value,
        ),
      );
    }
    for (final e in _announced.entries) {
      if (now.containsKey(e.key)) continue;
      final rule = e.value.rule;
      final u = state.unitById(e.key.split('/').last)!;
      final side = state.sideOf(u.side);
      final lost = switch (rule) {
        // Veren düştü ya da çekildi; geride güçlenen dost kaldıysa.
        BattleRule.attackAura || BattleRule.defenseAura =>
          !u.onField && side.field.isNotEmpty && !side.passivesSuppressed,
        BattleRule.feed || BattleRule.gozuKara => u.onField,
        _ => false,
      };
      if (lost) {
        _events.add(
          RuleTriggered(
            rule,
            u.side,
            unitId: u.id,
            value: e.value.value,
            ended: true,
          ),
        );
      }
    }
    _announced
      ..clear()
      ..addAll({for (final e in now.entries) e.key: e.value.$4});

    if (!kutBonuses) return;
    for (final side in Side.values) {
      final kut = state.sideOf(side).kut;
      final level = Rules.kutPowerCues.where((k) => kut >= k).lastOrNull ?? 0;
      if (level <= _kutAnnounced[side]!) continue;
      _kutAnnounced[side] = level;
      _events.add(
        RuleTriggered(
          BattleRule.kutPower,
          side,
          value: kutPowerOf(side),
          count: kut,
        ),
      );
    }
  }

  // ---------------------------------------------------------------------
  // Yardımcılar

  /// Sahadaki canlı kahramanlar, yuva sırasıyla (deterministik sıra).
  Iterable<Unit> _sortedField(Side side) {
    final list = state.sideOf(side).field.toList()
      ..sort((a, b) => a.slot!.compareTo(b.slot!));
    return list;
  }

  Object _ownFieldUnit(Side side, String id) {
    final u = state.unitById(id);
    if (u == null || u.side != side) {
      return const Rejection(RejectionCode.unknownUnit);
    }
    if (!u.onField) return const Rejection(RejectionCode.notOnField);
    return u;
  }

  /// Saldırı engelleri.
  Rejection? _actBlock(Unit u) {
    if (u.attackedThisSira) return const Rejection(RejectionCode.alreadyActed);
    if (_justDeployedYer(u)) {
      return const Rejection(RejectionCode.justDeployed);
    }
    final rooted = u.statusOf(StatusKind.rooted);
    if (rooted != null) {
      return Rejection(
        RejectionCode.locked,
        source: rooted.source,
        sourceSide: rooted.sourceSide,
      );
    }
    return null;
  }

  bool _justDeployedYer(Unit u) =>
      u.def.team == Team.yer && u.deployedOnSira == state.sira;

  int _tozCost(Unit u, TozDef toz) {
    var cost = toz.kutCost;
    if (u.def.team == Team.gok) cost -= Rules.gokBilgelikDiscount;
    return cost < 1 ? 1 : cost;
  }

  void _withdrawUnit(Unit u) {
    u.location = UnitLocation.withdrawn;
    u.slot = null;
    u.withdrawnOnSira = state.sira;
    u.restedSira = 0;
    // Dinlenmeye çekilen kahramanın Töz ve mucize etkileri silinir.
    u.statuses.clear();
    _events.add(UnitWithdrawn(u.id));
  }

  Rejection? _notDeployable(Unit? u, Side side) {
    if (u == null || u.side != side) {
      return const Rejection(RejectionCode.notOnBench);
    }
    if (u.location == UnitLocation.withdrawn && !u.deployable) {
      return const Rejection(RejectionCode.resting);
    }
    if (!u.deployable) return const Rejection(RejectionCode.notOnBench);
    return null;
  }

  bool _withdrewThisSira(Side side) =>
      state
          .sideOf(side)
          .units
          .where((u) => u.withdrawnOnSira == state.sira)
          .length >=
      Rules.withdrawalsPerSira;

  void _deployUnit(Unit u, int slot) {
    for (final f in state.sideOf(u.side).units) {
      if (f.location == UnitLocation.dead && f.slot == slot) f.slot = null;
    }
    u.location = UnitLocation.field;
    u.slot = slot;
    u.deployedOnSira = state.sira;
    u.attackedThisSira = false;
    _events.add(UnitDeployed(u.id, slot));
  }

  void _kill(Unit u, {bool sacrificed = false}) {
    if (!sacrificed &&
        !u.reborn &&
        u.def.passive?.kind == PassiveKind.rebirth &&
        !state.sideOf(u.side).passivesSuppressed) {
      u.rebirthPending = true;
    }
    u.hp = 0;
    u.location = UnitLocation.dead;
    // Yuvası boşalmaz: ölü kahraman yerine biri sürülene dek sahada düşmüş
    // olarak kalır ve takımın can oranına 0 canla girer (Murat 20 Ara).
    u.statuses.clear();
    _events.add(UnitDied(u.id, sacrificed: sacrificed));
    if (u.rebirthPending) {
      _tell(
        BattleRule.emberLeft,
        u,
        value: u.def.passive!.valuesFor(u.tier)[0],
      );
    }
    _soulHarvest(u);
  }

  void _heal(Unit u, int amount, {String? by, String? cause}) {
    final boost = u.gear.healBoost;
    if (boost > 0) amount = (amount * (1 + boost)).round();
    final cut = _healCutOn(u);
    if (cut > 0) amount = (amount * (1 - cut)).round();
    final before = u.hp;
    u.hp = (u.hp + amount).clamp(0, u.maxHp);
    if (u.hp > before) {
      _events.add(UnitHealed(u.id, u.hp - before, sourceId: by, cause: cause));
      if (cut > 0 && u.onField) {
        final by = _fieldPassive(u.side.other, PassiveKind.healCut);
        if (by != null) _tell(BattleRule.healCut, by, target: u, value: cut);
      }
    }
  }

  /// Al Basması: [u]'nun rakip sahasındaki en güçlü şifa kesintisi.
  double _healCutOn(Unit u) {
    final enemy = u.side.other;
    if (state.sideOf(enemy).passivesSuppressed) return 0;
    var best = 0.0;
    for (final x in _sortedField(enemy)) {
      final p = x.def.passive;
      if (p?.kind != PassiveKind.healCut) continue;
      final v = p!.valuesFor(x.tier)[0];
      if (v > best) best = v;
    }
    return best;
  }

  void _gainKut(Side side, int amount) {
    final s = state.sideOf(side);
    final before = s.kut;
    s.kut = (s.kut + amount).clamp(0, Rules.kutCap);
    if (before + amount > Rules.kutCap && _kutFullSaid.add(side)) {
      _events.add(RuleTriggered(BattleRule.kutFull, side, count: Rules.kutCap));
    }
    if (s.kut != before) _events.add(KutChanged(side, s.kut, s.kut - before));
  }

  void _spendKut(Side side, int amount) {
    final s = state.sideOf(side);
    s.kut -= amount;
    _events.add(KutChanged(side, s.kut, -amount));
  }

  void _shuffle(List<Unit> list) {
    for (var i = list.length - 1; i > 0; i--) {
      final j = state.rng.nextInt(i + 1);
      final t = list[i];
      list[i] = list[j];
      list[j] = t;
    }
  }
}
