/// Kahraman uyumu (kamla bağ), 0-100 (Murat 17 Ara; sıfırlamadan önceki
/// uyum kararlarından).
///
/// - Her kahraman 50 ile başlar.
/// - Sahada savaşınca +2, kazanınca +1 daha. Yedekte kalıp hiç girmeyen
///   kahramanın uyumu düşmez (Murat 17 Ara: savaşa gidip XP alıyor).
/// - Hiç savaşa götürülmediği her gün −1 (sürekli, saat saat işler).
/// - Mizaç: sadık yarı hızla düşer ve 30'un altına inmez; asi iki kat
///   hızla düşer ve sıfıra kadar iner; dengeli normal.
/// - Etki: 30'un altında saldırı emrini dinlemeyebilir (%5'ten başlar,
///   0'da %35; paylaşılan tohumla). 70'in üstünde temel statlara +%0'dan
///   100'de +%10'a kadar.
///
/// Şimdilik telefonda tutulur; hesap kaydı (Supabase) gelince oraya taşınır.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

class _Record {
  _Record(this.score, this.since);

  /// [since] anındaki puan.
  double score;

  /// Son savaşa götürüldüğü (ya da kaydın başladığı) an, ms.
  int since;
}

/// Kahramanların uyum puanları (telefonda).
class HeroBond extends ChangeNotifier {
  HeroBond._();

  static final HeroBond instance = HeroBond._();

  static const _key = 'hero_bond';

  final Map<String, _Record> _records = {};
  bool _loaded = false;

  /// Test için saat (ms); verilmezse gerçek saat.
  @visibleForTesting
  int Function() now = () => DateTime.now().millisecondsSinceEpoch;

  /// Şu anki uyum (götürülmediği günlerin kaybı işlenmiş).
  double scoreOf(String heroId) {
    final r = _records[heroId];
    if (r == null) return BondRules.start;
    final days = max(0, now() - r.since) / Duration.millisecondsPerDay;
    if (days <= 0) return r.score;
    return applyBondDelta(
      r.score,
      -BondRules.idleLossPerDay * days,
      temperamentOf(heroId),
    );
  }

  /// Ekranda gösterilen tam sayı.
  int displayOf(String heroId) => scoreOf(heroId).floor();

  double disobeyChanceOf(String heroId) => disobeyChanceFor(scoreOf(heroId));
  double statFactorOf(String heroId) => bondStatFactor(scoreOf(heroId));

  /// Henüz kaydı olmayan kahramanlar için saat başlatılır (hiç
  /// götürülmeyenler de günden güne düşsün).
  void ensure(Iterable<String> heroIds) {
    var changed = false;
    for (final id in heroIds) {
      if (_records.containsKey(id)) continue;
      _records[id] = _Record(BondRules.start, now());
      changed = true;
    }
    if (changed) _save();
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final e in prefs.getStringList(_key) ?? const <String>[]) {
        final p = e.split(':');
        if (p.length != 3) continue;
        final score = double.tryParse(p[1]);
        final since = int.tryParse(p[2]);
        if (score != null && since != null) {
          _records[p[0]] = _Record(score, since);
        }
      }
    } catch (_) {
      return;
    }
    notifyListeners();
  }

  /// Maç sonu: takımdaki her kahraman götürülmüş sayılır (düşüş saati
  /// sıfırlanır); sahaya çıkanlar +2, kazanınca +1 daha. Önceki/sonraki
  /// puanlar döner.
  Map<String, (int, int)> afterBattle({
    required Iterable<String> team,
    required Set<String> fought,
    required bool won,
  }) {
    final t = now();
    final result = <String, (int, int)>{};
    for (final id in team) {
      final before = scoreOf(id);
      var delta = 0.0;
      if (fought.contains(id)) {
        delta += BondRules.fieldGain;
        if (won) delta += BondRules.winGain;
      }
      final after = applyBondDelta(before, delta, temperamentOf(id));
      _records[id] = _Record(after, t);
      result[id] = (before.floor(), after.floor());
    }
    notifyListeners();
    _save();
    return result;
  }

  /// Test paneli: puanı doğrudan ayarlar.
  void setScore(String heroId, double score) {
    _records[heroId] = _Record(score.clamp(0, BondRules.max), now());
    notifyListeners();
    _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, [
        for (final e in _records.entries)
          '${e.key}:${e.value.score.toStringAsFixed(3)}:${e.value.since}',
      ]);
    } catch (_) {
      // Kayıt yapılamazsa yalnız bu oturumda geçerli kalır.
    }
  }
}
