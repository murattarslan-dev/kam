/// Savaş boyu katkı sayıları (rapor ve ganimet XP'si için puan).
library;

import 'package:kam_engine/kam_engine.dart';

/// Bir kahramanın savaş boyu sayıları.
class UnitTally {
  /// Düşmana verilen hasar.
  int dealt = 0;

  /// Dosta verilen hasar (Öfke körlüğü, Kargaşa).
  int friendly = 0;

  /// Bunun kendi kusurundan (Öfke körlüğü) gelen kısmı: yıldız puanından
  /// düşer. Kargaşa'da dosta vurmak rakibin mucizesidir, puana yazılmaz.
  int friendlyOwnFault = 0;

  int taken = 0;

  /// Dostlara verdiği şifa (Töz'le, Kan Bedeli'nde kurban olarak); kendine
  /// verdiği hariç.
  int healGiven = 0;

  /// Aldığı şifa (kimden olursa olsun, mucize ve dinlenme dahil).
  int healReceived = 0;
  int kills = 0;
  int crits = 0;
  int toz = 0;

  /// Kime ne kadar hasar verdi (dost ya da düşman), kime ne kadar şifa verdi;
  /// kimlik → miktar.
  final Map<String, int> damageTo = {};
  final Map<String, int> healTo = {};

  /// Yansıtılan hasar (Börü Yüreği); verilen hasarda görünür, puanı
  /// savunmaya yazılır.
  int reflected = 0;

  /// Dostların vuruşuna kattığı ek hasar (buff, aura, besleme, Kan Bedeli).
  int supportDamage = 0;

  /// Hasar azaltmayla önlediği ve alayla üstüne çektiği hasar.
  int defended = 0;

  final Map<String, int> supportTo = {};
  final Map<String, int> defendedFor = {};

  /// Katkı puanının dört başlığı (Murat 17 Ara).
  int get attackPts =>
      dealt - reflected + (ContributionWeights.perKill * kills).round();
  int get supportPts => healGiven + supportDamage;
  int get defensePts => defended + reflected;
  int get minusPts => friendlyOwnFault;

  double get score =>
      ContributionWeights.attack * attackPts +
      ContributionWeights.support * supportPts +
      ContributionWeights.defense * defensePts -
      ContributionWeights.minus * minusPts;
}

/// Katkı puanı ağırlıkları (başta 1:1; denge için yalnız burası değişir).
abstract final class ContributionWeights {
  static const attack = 1.0;
  static const support = 1.0;
  static const defense = 1.0;
  static const minus = 1.0;

  /// Saldırı başlığında düşürülen düşman başına puan.
  static const perKill = 200.0;
}

class BattleStats {
  final Map<String, UnitTally> _by = {};
  final Map<String, String> _lastHitter = {};

  UnitTally of(String unitId) => _by.putIfAbsent(unitId, UnitTally.new);

  void reset() {
    _by.clear();
    _lastHitter.clear();
  }

  void add(BattleState s, List<BattleEvent> events) {
    for (final e in events) {
      switch (e) {
        case DamageDealt(:final sourceId, :final targetId, :final amount):
          if (e.miss) break;
          final src = s.unitById(sourceId);
          final dst = s.unitById(targetId);
          of(targetId).taken += amount;
          if (src == null || dst == null) break;
          final t = of(sourceId);
          t.damageTo[targetId] = (t.damageTo[targetId] ?? 0) + amount;
          if (src.side != dst.side) {
            t.dealt += amount;
            if (e.cause == 'yansima') t.reflected += amount;
            if (e.crit) t.crits++;
            _lastHitter[targetId] = sourceId;
          } else {
            t.friendly += amount;
            if (e.cause != MiracleId.kargasa.name) {
              t.friendlyOwnFault += amount;
            }
          }
        case HpLost(:final unitId, :final amount):
          of(unitId).taken += amount;
        case UnitHealed(:final unitId, :final amount, :final sourceId):
          of(unitId).healReceived += amount;
          if (sourceId != null) {
            final t = of(sourceId);
            // Kendini iyileştirmek takıma destek sayılmaz; dökümde görünür.
            if (sourceId != unitId) t.healGiven += amount;
            t.healTo[unitId] = (t.healTo[unitId] ?? 0) + amount;
          }
        case ContributionEarned(:final unitId, :final amount, :final forUnitId):
          final t = of(unitId);
          if (e.kind == ContributionKind.support) {
            t.supportDamage += amount;
            t.supportTo[forUnitId] = (t.supportTo[forUnitId] ?? 0) + amount;
          } else {
            t.defended += amount;
            t.defendedFor[forUnitId] = (t.defendedFor[forUnitId] ?? 0) + amount;
          }
        case TozUsed(:final unitId):
          of(unitId).toz++;
        case UnitDied(:final unitId, :final sacrificed):
          final killer = _lastHitter[unitId];
          if (!sacrificed && killer != null) of(killer).kills++;
        default:
          break;
      }
    }
  }

  /// Savaşın yıldızı: kazanan taraftan en yüksek puan (berabere ise iki
  /// taraftan); kimse bir şey yapmadıysa null.
  Unit? star(BattleState s) {
    final w = s.outcome?.winner;
    Unit? best;
    var bestScore = 0.0;
    for (final side in Side.values) {
      if (w != null && side != w) continue;
      for (final u in s.sideOf(side).units) {
        final sc = of(u.id).score;
        if (sc > bestScore) {
          bestScore = sc;
          best = u;
        }
      }
    }
    return best;
  }
}
