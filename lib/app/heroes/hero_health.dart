/// Savaşlar arası can (Murat 12 Ara, güncel hız 17:12).
///
/// - Kahraman savaştan kalan canıyla çıkar, sonraki savaşa o canla girer.
/// - Can 2500/sn dolar (statlar ×100 ölçekte, Murat 18 Ara) (herkes için aynı; araştırma düğümleri sonra).
/// - Ayrı "ölü" durumu yok: ölen kahraman savaş bittikten 1 sn sonra 2500
///   canla dirilir, canı ne kadarsa onunla savaşa alınabilir.
/// - Savaş içi evrimde can yüzdesi korunur; çıkışta 1. kademe canına aynı
///   oranla döner.
/// - Hızlandırma: ödüllü reklamla bir kahraman, kristalle tüm kadro anında
///   dolar. Kristal bedeli sabit değil, dolacak can kadar (Murat 19 Ara):
///   kendiliğinden dolması 1 dakika sürecek can başına 1 kristal. Reklam
///   henüz yok; test derlemesinde doldurma ücretsiz.
///
/// Şimdilik telefonda tutulur; hesap kaydı (Supabase) gelince oraya taşınır.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../economy/economy_rules.dart';

abstract final class HealthRules {
  static const regenPerSecond = 2500.0;
  static const reviveDelayMs = 1000;
  static const reviveHp = 2500;
}

class _Record {
  _Record(this.hp, this.at);

  /// [at] anındaki can (mutlak).
  final int hp;

  /// ms; ölüm kaydında diriliş anı.
  final int at;
}

/// Kahramanların savaş dışındaki canı. Kaydı olmayan kahraman tam canlı.
class HeroHealth extends ChangeNotifier {
  HeroHealth._();

  static final HeroHealth instance = HeroHealth._();

  static const _key = 'hero_health.v2'; // v2: can ×100 ölçek

  final Map<String, _Record> _records = {};
  bool _loaded = false;

  @visibleForTesting
  int Function() now = () => DateTime.now().millisecondsSinceEpoch;

  /// [maxHp] (1. kademe, seviye ve uyum dahil) üstünden şu anki can.
  int hpOf(String heroId, int maxHp) {
    final r = _records[heroId];
    if (r == null) return maxHp;
    final t = now();
    if (t < r.at) return 0; // diriliş bekleniyor
    final regen = (t - r.at) / 1000 * HealthRules.regenPerSecond;
    return min(maxHp, r.hp + regen.floor());
  }

  double ratioOf(String heroId, int maxHp) =>
      maxHp <= 0 ? 1 : hpOf(heroId, maxHp) / maxHp;

  /// Tam dolmasına kalan süre.
  Duration timeToFull(String heroId, int maxHp) {
    final r = _records[heroId];
    if (r == null) return Duration.zero;
    final t = now();
    final missing = maxHp - hpOf(heroId, maxHp);
    if (missing <= 0) return Duration.zero;
    final wait = max(0, r.at - t);
    return Duration(
      milliseconds: wait + (missing / HealthRules.regenPerSecond * 1000).ceil(),
    );
  }

  bool isFull(String heroId, int maxHp) => hpOf(heroId, maxHp) >= maxHp;

  /// Tam cana eksik kalan can.
  int missingOf(String heroId, int maxHp) => maxHp - hpOf(heroId, maxHp);

  /// [heroes] (kimlik → en çok can) için kristalle doldurma bedeli: dolacak
  /// can kadar (bkz. EconomyRules.crystalForHeal).
  int healCost(Map<String, int> heroes) {
    var missing = 0;
    for (final e in heroes.entries) {
      missing += missingOf(e.key, e.value);
    }
    return EconomyRules.crystalForHeal(
      missing,
      regenPerSecond: HealthRules.regenPerSecond,
    );
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final e in prefs.getStringList(_key) ?? const <String>[]) {
        final p = e.split(':');
        if (p.length != 3) continue;
        final hp = int.tryParse(p[1]);
        final at = int.tryParse(p[2]);
        if (hp != null && at != null) _records[p[0]] = _Record(hp, at);
      }
    } catch (_) {
      return;
    }
    notifyListeners();
  }

  /// Savaş sonu: kahraman kalan can oranıyla çıkar; ölü (oran 0) ise
  /// 1 sn sonra 2500 canla dirilir.
  void afterBattle(Map<String, ({double ratio, int maxHp})> exits) {
    final t = now();
    for (final e in exits.entries) {
      final maxHp = e.value.maxHp;
      final hp = (maxHp * e.value.ratio.clamp(0.0, 1.0)).round();
      _records[e.key] = hp <= 0
          ? _Record(
              min(HealthRules.reviveHp, maxHp),
              t + HealthRules.reviveDelayMs,
            )
          : _Record(hp, t);
    }
    notifyListeners();
    _save();
  }

  /// Ödüllü reklam: bir kahraman anında dolar.
  void fill(String heroId) {
    _records.remove(heroId);
    notifyListeners();
    _save();
  }

  /// Kristal: tüm kadro anında dolar.
  void fillAll() {
    _records.clear();
    notifyListeners();
    _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, [
        for (final e in _records.entries)
          '${e.key}:${e.value.hp}:${e.value.at}',
      ]);
    } catch (_) {
      // Kayıt yapılamazsa yalnız bu oturumda geçerli kalır.
    }
  }
}
