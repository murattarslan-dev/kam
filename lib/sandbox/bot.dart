/// Test ekranı için basit, açgözlü bot. Motorun kurallarını denemek için
/// yeterli; gerçek yapay zekâ değildir.
library;

import 'package:kam_engine/kam_engine.dart';

class SandboxBot {
  SandboxBot(this.side);

  final Side side;

  /// Şu an yapılacak tek hamleyi önerir. [tried] aynı sırada reddedilmiş
  /// hamlelerin anahtarları; tekrar önerilmez.
  BattleAction next(Battle battle, Set<String> tried) {
    final s = battle.state;
    final me = s.sideOf(side);
    final foe = s.sideOf(side.other);
    final field = me.field.toList();
    final enemies = foe.field
        .where((u) => u.statusOf(StatusKind.untargetable) == null)
        .toList();

    BattleAction? pick(String key, BattleAction a) {
      if (tried.contains(key)) return null;
      tried.add(key);
      return a;
    }

    // 1. Boş yuvaya yedek sür.
    for (final b in me.deployable) {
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

    // 2. Mucizeler.
    if (enemies.isNotEmpty) {
      final lowEnemies = enemies
          .where((u) => u.hpRatio < MiracleRules.olumCagrisiThreshold)
          .length;
      if (lowEnemies >= 2) {
        final a = _miracle(me, MiracleId.olumCagrisi, tried);
        if (a != null) return a;
      }
      final avg = field.isEmpty
          ? 1.0
          : field.map((u) => u.hpRatio).reduce((a, b) => a + b) / field.length;
      if (avg < 0.45) {
        final a = _miracle(me, MiracleId.akSu, tried);
        if (a != null) return a;
      }
      if (enemies.length >= 3 && me.kut >= 14) {
        final a = _miracle(me, MiracleId.kargasa, tried);
        if (a != null) return a;
      }
    }

    // 3. Evrim (Kut yeterliyse, en güçlüden başla).
    for (final u in field) {
      if (u.tier < u.ownedTier) {
        final cost = Rules.evolveCost(u.tier + 1);
        if (me.kut >= cost + 1) {
          final a = pick('evolve${u.id}', Evolve(side, unitId: u.id));
          if (a != null) return a;
        }
      }
    }

    // 4. Töz: hasar verenler en zayıf düşmana, diğerleri doğrudan.
    for (final u in field) {
      for (final index in [2, 1]) {
        final toz = index == 1 ? u.def.toz1 : u.def.toz2;
        if (toz == null || u.tier < index + 1) continue;
        if (u.tozCooldowns[index - 1] > 0 || me.kut < toz.kutCost) continue;
        String? target;
        if (toz.target == TozTarget.enemy) {
          if (enemies.isEmpty) continue;
          target = _bestTarget(battle, u, enemies).id;
        } else if (toz.target == TozTarget.ally) {
          target = field.first.id;
        } else if (toz.target == TozTarget.enemyResting) {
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
        }
        final a = pick(
          'toz${u.id}$index',
          UseToz(side, unitId: u.id, index: index, targetId: target),
        );
        if (a != null) return a;
      }
    }

    // 5. Saldırılar.
    for (final u in field) {
      if (!battle.canAttackVisible(u.id) || enemies.isEmpty) continue;
      final t = _bestTarget(battle, u, enemies);
      final a = pick(
        'attack${u.id}',
        Attack(side, attackerId: u.id, targetId: t.id),
      );
      if (a != null) return a;
    }

    return Pass(side);
  }

  BattleAction? _miracle(SideState me, MiracleId id, Set<String> tried) {
    final def = miracleDefs[id]!;
    if (!me.availableMiracles.contains(id) ||
        me.usedMiracles.containsKey(id) ||
        me.kut < def.kutCost) {
      return null;
    }
    final key = 'm${id.name}';
    if (tried.contains(key)) return null;
    tried.add(key);
    return CastMiracle(side, miracle: id);
  }

  /// Öldürebileceği varsa onu, yoksa en çok hasar vereceğini seçer.
  Unit _bestTarget(Battle battle, Unit attacker, List<Unit> enemies) {
    Unit best = enemies.first;
    var bestScore = -1.0;
    for (final e in enemies) {
      final dmg = battle.damageOf(attacker, e);
      final kills = dmg >= e.hp;
      final score =
          (kills ? 100000 : 0) + dmg / e.maxHp * 1000 + (1 - e.hpRatio);
      if (score > bestScore) {
        bestScore = score;
        best = e;
      }
    }
    return best;
  }
}
