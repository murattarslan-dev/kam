/// Kahraman tecrübesi (XP) ve seviye (Murat 17 Ara).
///
/// Maç sonu dağıtım: havuz takımın toplam katkı puanı kadardır (Murat
/// 17 Ara: sabit değil, skorla orantılı). Yarısı takımdaki herkese eşit
/// (savaşa hiç girmeyen yedek dahil), yarısı takım içi katkı payına göre.
/// Takım ortalamasının altındaki kahraman, altında kaldığı her tam seviye
/// için +%10 (en fazla +%50) yetişme bonusu alır.
///
/// Seviye eğrisi (Murat 17 Ara): kahraman seviyesi kesintisiz 1-50.
/// 1→2 5000 XP, sonraki her basamak ×1,095 (ölçüldü: 2. seviye ~4 savaş,
/// 20. ~157 savaş, 50. ~970 savaş; her savaşa giren kahraman için).
/// 20. seviyede 2. kademe, 50. seviyede 3. kademe açılır (kam seviyesi
/// kapısı da aranır, bkz. kam_level.dart). Her seviye temel statlara +%2.
///
/// Şimdilik telefonda tutulur; hesap kaydı (Supabase) gelince oraya taşınır.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// XP sayıları (başlangıç değerleri, dengelenecek).
abstract final class XpRules {
  /// Takım havuzu = takımın toplam katkı puanı × bu çarpan.
  /// Statlar ×100 ölçekte (Murat 18 Ara), katkı puanı da ×100: çarpan
  /// 1,75'ten 0,0175'e indi, XP aynı kaldı.
  static const poolPerScore = 0.0175;

  /// Havuzun eşit dağıtılan kısmı; kalanı katkı payına göre.
  static const equalShare = 0.5;

  /// Ortalamanın altındaki her tam seviye için bonus ve tavanı.
  static const catchUpPerLevel = 0.10;
  static const catchUpMax = 0.50;

  /// 1. seviyeden 2.'ye geçmek için gereken XP; sonraki her basamak
  /// öncekinin [stepGrowth] katı.
  static const firstStep = 5000;
  static const stepGrowth = 1.095;

  /// En yüksek seviye; burada XP birikmeyi bırakır.
  static const maxLevel = 50;

  /// Kademenin açıldığı kahraman seviyesi: [1, 2. kademe, 3. kademe].
  static const tierLevels = [1, 20, 50];

  /// Seviye başına temel statlara eklenen pay.
  static const statPerLevel = 0.02;
}

/// [level]'dan bir sonrakine geçmek için gereken XP (son seviyede 0).
int xpToNext(int level) => level >= XpRules.maxLevel
    ? 0
    : (XpRules.firstStep * pow(XpRules.stepGrowth, level - 1)).round();

/// [level]'a ulaşmak için gereken toplam XP.
int xpForLevel(int level) {
  var total = 0;
  for (var l = 1; l < min(level, XpRules.maxLevel); l++) {
    total += xpToNext(l);
  }
  return total;
}

/// Seviyenin açtığı en yüksek kademe (kam kapısı hariç).
int tierForLevel(int level) {
  var tier = 1;
  for (var t = 2; t <= XpRules.tierLevels.length; t++) {
    if (level >= XpRules.tierLevels[t - 1]) tier = t;
  }
  return tier;
}

/// Seviyenin temel statlara çarpanı (seviye 1 = 1,0; 50 = 1,98).
double levelStatFactor(int level) =>
    1 + XpRules.statPerLevel * (level.clamp(1, XpRules.maxLevel) - 1);

/// Toplam XP'den seviye (1'den başlar, en çok [XpRules.maxLevel]).
int levelForXp(int xp) {
  var level = 1;
  var left = xp;
  while (level < XpRules.maxLevel && left >= xpToNext(level)) {
    left -= xpToNext(level);
    level++;
  }
  return level;
}

/// Seviye içindeki ilerleme (0..1); son seviyede 1.
double levelProgress(int xp) {
  final level = levelForXp(xp);
  if (level >= XpRules.maxLevel) return 1;
  return (xp - xpForLevel(level)) / xpToNext(level);
}

class XpEntrant {
  const XpEntrant({
    required this.heroId,
    required this.score,
    required this.level,
  });

  final String heroId;

  /// Savaş raporundaki katkı puanı (eksiye düşerse 0 sayılır).
  final double score;
  final int level;
}

class XpGain {
  const XpGain({
    required this.equal,
    required this.contribution,
    required this.catchUp,
  });

  final int equal;
  final int contribution;
  final int catchUp;

  int get total => equal + contribution + catchUp;
}

/// Takımın maç havuzu: toplam (eksiye düşmeyen) katkı puanı × çarpan.
int teamXpPool(Iterable<double> scores) =>
    (scores.fold(0.0, (a, b) => a + max(0.0, b)) * XpRules.poolPerScore)
        .round();

/// Bir takımın maç sonu XP'si; kahraman kimliği → kazanç. [pool]
/// verilmezse takımın toplam katkı puanından hesaplanır.
Map<String, XpGain> allocateXp(List<XpEntrant> team, {int? pool}) {
  if (team.isEmpty) return const {};
  final total = pool ?? teamXpPool(team.map((e) => e.score));
  final equalPool = total * XpRules.equalShare;
  final contribPool = total - equalPool;
  final scores = [for (final e in team) max(0.0, e.score)];
  final totalScore = scores.fold(0.0, (a, b) => a + b);
  final avgLevel = team.fold(0, (a, e) => a + e.level) / team.length;
  return {
    for (final (i, e) in team.indexed)
      e.heroId: () {
        final equal = equalPool / team.length;
        // Kimse katkı yapmadıysa (ör. hemen çekilme) bu pay da eşit dağılır.
        final contrib = totalScore > 0
            ? contribPool * scores[i] / totalScore
            : contribPool / team.length;
        final below = (avgLevel - e.level).floor();
        final pct = below <= 0
            ? 0.0
            : min(XpRules.catchUpMax, below * XpRules.catchUpPerLevel);
        return XpGain(
          equal: equal.round(),
          contribution: contrib.round(),
          catchUp: ((equal + contrib) * pct).round(),
        );
      }(),
  };
}

/// Kahramanların toplam XP'si (telefonda).
class HeroXp extends ChangeNotifier {
  HeroXp._();

  static final HeroXp instance = HeroXp._();

  static const _key = 'hero_xp';

  final Map<String, int> _xp = {};
  bool _loaded = false;

  int xpOf(String heroId) => _xp[heroId] ?? 0;
  int levelOf(String heroId) => levelForXp(xpOf(heroId));

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final e in prefs.getStringList(_key) ?? const <String>[]) {
        final parts = e.split(':');
        final n = parts.length == 2 ? int.tryParse(parts[1]) : null;
        if (n != null) _xp[parts[0]] = n;
      }
    } catch (_) {
      return;
    }
    notifyListeners();
  }

  Future<void> add(Map<String, XpGain> gains) async {
    for (final e in gains.entries) {
      _xp[e.key] = min(
        xpOf(e.key) + e.value.total,
        xpForLevel(XpRules.maxLevel),
      );
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, [
        for (final e in _xp.entries) '${e.key}:${e.value}',
      ]);
    } catch (_) {
      // Kayıt yapılamazsa yalnız bu oturumda geçerli kalır.
    }
  }
}
