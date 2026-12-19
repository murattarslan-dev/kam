/// Kam seviyesi ve mertebeler (Murat 17 Ara).
///
/// Kam seviyesinin sonu yoktur. Kam her savaş sonunda, takımın XP
/// havuzunun beşte biri kadar puan alır (her savaşa giren bir kahramanın
/// ortalama payı). Basamaklar doğrusal büyür: 1→2 3000, sonra her basamak
/// +600 (sonsuz seviyede üstel eğri tıkanırdı). Ölçüm (her savaşa aynı
/// takımla): kam 20 ~105, kam 50 ~330 savaş; sahadaki kahraman 20. seviyeye
/// ~120 savaşta vardığı için kam kapısı normal oyunda takılmaz.
///
/// Kademe kapısı: kahraman seviyesi eşiğinin yanında kam seviyesi de
/// aranır (2. kademe kam 20, 3. kademe kam 50). Normal oyunda kam önde
/// gider; kapı yalnız kristalle XP alıp kahramanı hızla şişirmeyi durdurur.
///
/// Sıralama için mertebeler kam seviyesinden okunur; son mertebeden sonra
/// her [KamRules.starEvery] seviye bir yıldız eklenir.
///
/// Şimdilik telefonda tutulur; hesap kaydı (Supabase) gelince oraya taşınır.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hero_xp.dart';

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

class KamProgress extends ChangeNotifier {
  KamProgress._();

  static final KamProgress instance = KamProgress._();

  static const _key = 'kam_xp';

  int _xp = 0;
  bool _loaded = false;

  int get xp => _xp;
  int get level => kamLevelForXp(_xp);
  Mertebe get mertebe => mertebeFor(level);
  int get stars => mertebeStars(level);

  /// Seviye içindeki XP ve basamak.
  int get xpIntoLevel => _xp - kamXpForLevel(level);
  int get xpStep => kamXpToNext(level);

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _xp = prefs.getInt(_key) ?? 0;
    } catch (_) {
      return;
    }
    notifyListeners();
  }

  Future<void> add(int gain) async {
    if (gain <= 0) return;
    _xp += gain;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_key, _xp);
    } catch (_) {
      // Kayıt yapılamazsa yalnız bu oturumda geçerli kalır.
    }
  }
}
