/// Kahraman tecrübesi (XP) ve seviye (Murat 17 Ara).
///
/// Maç sonu dağıtım: havuz takımın toplam katkı puanı kadardır (Murat
/// 17 Ara: sabit değil, skorla orantılı). Yarısı takımdaki herkese eşit
/// (savaşa hiç girmeyen yedek dahil), yarısı takım içi katkı payına göre.
/// Takım ortalamasının altındaki kahraman, altında kaldığı her tam seviye
/// için +%10 (en fazla +%50) yetişme bonusu alır.
///
/// Seviye eğrisi: 1→2 5000 XP, sonraki her basamak ×2,5. Her seviye
/// temel statlara +%2 ekler; kademe başına en çok 10 seviye sayılır.
///
/// Şimdilik telefonda tutulur; hesap kaydı (Supabase) gelince oraya taşınır.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// XP sayıları (başlangıç değerleri, dengelenecek).
abstract final class XpRules {
  /// Takım havuzu = takımın toplam katkı puanı × bu çarpan.
  static const poolPerScore = 1.75;

  /// Havuzun eşit dağıtılan kısmı; kalanı katkı payına göre.
  static const equalShare = 0.5;

  /// Ortalamanın altındaki her tam seviye için bonus ve tavanı.
  static const catchUpPerLevel = 0.10;
  static const catchUpMax = 0.50;

  /// 1. seviyeden 2.'ye geçmek için gereken XP; sonraki her basamak
  /// öncekinin [stepGrowth] katı.
  static const firstStep = 5000;
  static const stepGrowth = 2.5;

  /// Seviye başına temel statlara eklenen pay ve kademe başına sayılan
  /// en yüksek seviye (fazlası XP olarak birikir, kademe atlayınca işler).
  static const statPerLevel = 0.02;
  static const levelsPerTier = 10;
}

/// [level]'dan bir sonrakine geçmek için gereken XP.
int xpToNext(int level) =>
    (XpRules.firstStep * pow(XpRules.stepGrowth, level - 1)).round();

/// [level]'a ulaşmak için gereken toplam XP.
int xpForLevel(int level) {
  var total = 0;
  for (var l = 1; l < level; l++) {
    total += xpToNext(l);
  }
  return total;
}

/// Statlara işleyen seviye: sahip olunan kademenin tavanıyla sınırlı.
int effectiveLevel(int level, int ownedTier) =>
    min(level, XpRules.levelsPerTier * ownedTier);

/// Seviyenin temel statlara çarpanı (seviye 1 = 1,0).
double levelStatFactor(int level, int ownedTier) =>
    1 + XpRules.statPerLevel * (effectiveLevel(level, ownedTier) - 1);

/// Toplam XP'den seviye (1'den başlar).
int levelForXp(int xp) {
  var level = 1;
  var left = xp;
  while (left >= xpToNext(level)) {
    left -= xpToNext(level);
    level++;
  }
  return level;
}

/// Seviye içindeki ilerleme (0..1).
double levelProgress(int xp) {
  var level = 1;
  var left = xp;
  while (left >= xpToNext(level)) {
    left -= xpToNext(level);
    level++;
  }
  return left / xpToNext(level);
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
      _xp[e.key] = xpOf(e.key) + e.value.total;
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
