/// Kahraman tecrübesi (XP) ve seviye (Murat 17 Ara).
///
/// Maç sonu dağıtım: sabit bir havuzun yarısı takımdaki herkese eşit
/// (savaşa hiç girmeyen yedek dahil), yarısı takım içi katkı puanı payına
/// göre. Takım ortalamasının altındaki kahraman, altında kaldığı her tam
/// seviye için +%10 (en fazla +%50) yetişme bonusu alır.
///
/// Şimdilik telefonda tutulur; hesap kaydı (Supabase) gelince oraya taşınır.
/// Seviyenin statlara etkisi henüz yok.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// XP sayıları (başlangıç değerleri, dengelenecek).
abstract final class XpRules {
  /// Bir maçta takıma dağıtılan toplam XP (sonuçtan bağımsız, sabit).
  static const matchPool = 300;

  /// Havuzun eşit dağıtılan kısmı; kalanı katkı payına göre.
  static const equalShare = 0.5;

  /// Ortalamanın altındaki her tam seviye için bonus ve tavanı.
  static const catchUpPerLevel = 0.10;
  static const catchUpMax = 0.50;

  /// 1. seviyeden 2.'ye geçmek için gereken XP; her seviye bunu
  /// [stepGrowth] kadar artırır.
  static const firstStep = 100;
  static const stepGrowth = 50;
}

/// [level]'dan bir sonrakine geçmek için gereken XP.
int xpToNext(int level) => XpRules.firstStep + XpRules.stepGrowth * (level - 1);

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

/// Bir takımın maç sonu XP'si; kahraman kimliği → kazanç.
Map<String, XpGain> allocateXp(
  List<XpEntrant> team, {
  int pool = XpRules.matchPool,
}) {
  if (team.isEmpty) return const {};
  final equalPool = pool * XpRules.equalShare;
  final contribPool = pool - equalPool;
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
