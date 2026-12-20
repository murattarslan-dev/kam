/// Kahraman ve kam ilerleme kuralları (Murat 17 Ara): XP ve seviye, kam
/// seviyesi ve mertebeler, uyum, savaşlar arası can. Saf hesaplar;
/// sunucu ve istemci aynı kodu kullanır.
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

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

abstract final class KamRules {
  /// Kamın maç payı: takım havuzunun bu oranı.
  static const shareOfPool = 0.2;

  /// 1→2 basamağı ve sonraki her basamağa eklenen XP.
  static const firstStep = 3000;
  static const stepIncrement = 600;

  /// Kademenin açılması için gereken kam seviyesi: [1, 2. kademe, 3. kademe].
  static const tierGate = [1, 20, 50];

  /// Son mertebeden sonra kaç seviyede bir yıldız eklenir.
  static const starEvery = 50;
}

/// Kam mertebesi (sıralama rütbesi).
class Mertebe {
  const Mertebe(this.name, this.minLevel);

  final String name;
  final int minLevel;
}

/// Mertebeler (Murat 17 Ara onayladı).
const mertebeler = [
  Mertebe('Er', 1),
  Mertebe('Alp', 10),
  Mertebe('Batur', 25),
  Mertebe('Bey', 50),
  Mertebe('Yabgu', 80),
  Mertebe('Han', 120),
  Mertebe('Kağan', 170),
  Mertebe('Ulu Kam', 230),
];

/// Kam seviyesinin mertebesi.
Mertebe mertebeFor(int level) =>
    mertebeler.lastWhere((m) => level >= m.minLevel);

/// Son mertebedeki yıldız sayısı (ondan önce 0).
int mertebeStars(int level) {
  final last = mertebeler.last;
  if (level < last.minLevel) return 0;
  return (level - last.minLevel) ~/ KamRules.starEvery;
}

/// Bir sonraki mertebe (sonuncudaysa null).
Mertebe? nextMertebe(int level) {
  for (final m in mertebeler) {
    if (m.minLevel > level) return m;
  }
  return null;
}

int kamXpToNext(int level) =>
    KamRules.firstStep + KamRules.stepIncrement * (level - 1);

int kamXpForLevel(int level) {
  // Doğrusal basamakların toplamı (aritmetik dizi).
  final n = level - 1;
  return n * KamRules.firstStep + KamRules.stepIncrement * n * (n - 1) ~/ 2;
}

int kamLevelForXp(int xp) {
  var level = 1;
  while (kamXpForLevel(level + 1) <= xp) {
    level++;
  }
  return level;
}

/// Kam seviyesinin izin verdiği en yüksek kademe.
int kamTierCap(int kamLevel) {
  var tier = 1;
  for (var t = 2; t <= KamRules.tierGate.length; t++) {
    if (kamLevel >= KamRules.tierGate[t - 1]) tier = t;
  }
  return tier;
}

/// Kahramanın sahip olunan kademesi: kahraman seviyesi, kam seviyesi
/// eşikleri ve o kademenin yıldızları (Murat 19 Ara: 2. kademe 5, 3. kademe
/// 10 yıldız) birlikte aranır. [stars] verilmezse yıldız aranmaz.
int ownedTierFor({
  required int heroLevel,
  required int kamLevel,
  int stars = Rules.starsPerTier * 2,
}) => min(
  min(tierForLevel(heroLevel), kamTierCap(kamLevel)),
  1 + min(2, stars ~/ Rules.starsPerTier),
);

/// Takım havuzundan kamın maç payı.
int kamGainFromPool(int teamPool) => (teamPool * KamRules.shareOfPool).round();

enum Temperament { sadik, dengeli, asi }

abstract final class BondRules {
  static const start = 50.0;
  static const max = 100.0;

  static const fieldGain = 2.0;
  static const winGain = 1.0;

  /// Savaşa götürülmeyen kahramanın günlük kaybı (dengeli mizaç).
  static const idleLossPerDay = 1.0;

  /// Sadık mizacın taban puanı.
  static const loyalFloor = 30.0;

  /// Söz dinlememe 30'un altında başlar: %5, 0'da %35.
  static const disobeyBelow = 30.0;
  static const disobeyMin = 0.05;
  static const disobeyMax = 0.35;

  /// Stat bonusu 70'in üstünde başlar, 100'de +%10.
  static const bonusAbove = 70.0;
  static const bonusMax = 0.10;
}

/// Mizaç (12 Ara dağılımı; Bayanay sonradan geldi, dengeli sayıldı).
const _temperaments = {
  'bozkurt': Temperament.sadik,
  'tepegoz': Temperament.sadik,
  'yutpa': Temperament.sadik,
  'huma': Temperament.sadik,
  'semruk': Temperament.sadik,
  'sahmeran': Temperament.asi,
  'tulpar': Temperament.asi,
  'dagHani': Temperament.asi,
  'alKarisi': Temperament.asi,
  'yalcuk': Temperament.asi,
};

Temperament temperamentOf(String heroId) =>
    _temperaments[heroId] ?? Temperament.dengeli;

/// Mizaca göre düşüş hızı çarpanı.
double _lossFactor(Temperament t) => switch (t) {
  Temperament.sadik => 0.5,
  Temperament.dengeli => 1.0,
  Temperament.asi => 2.0,
};

double _floor(Temperament t) =>
    t == Temperament.sadik ? BondRules.loyalFloor : 0.0;

/// Uyumu [delta] kadar değiştirir; düşüşte mizaç hızı ve tabanı işler.
double applyBondDelta(double score, double delta, Temperament t) {
  if (delta >= 0) return min(BondRules.max, score + delta);
  final floor = _floor(t);
  if (score <= floor) return score;
  return max(floor, score + delta * _lossFactor(t));
}

/// Saldırı emrini dinlememe olasılığı.
double disobeyChanceFor(double score) {
  if (score >= BondRules.disobeyBelow) return 0;
  final depth = (BondRules.disobeyBelow - score) / BondRules.disobeyBelow;
  return BondRules.disobeyMin +
      (BondRules.disobeyMax - BondRules.disobeyMin) * depth.clamp(0.0, 1.0);
}

/// Temel statlara uyum çarpanı (1,0 .. 1,1).
double bondStatFactor(double score) {
  if (score <= BondRules.bonusAbove) return 1;
  final t =
      (score - BondRules.bonusAbove) / (BondRules.max - BondRules.bonusAbove);
  return 1 + BondRules.bonusMax * t.clamp(0.0, 1.0);
}

abstract final class HealthRules {
  static const regenPerSecond = 2500.0;
  static const reviveDelayMs = 1000;
  static const reviveHp = 2500;
}

