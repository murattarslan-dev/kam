/// Oyuncunun akçesi ve altı element cevheri (Murat 19 Ara). Kristal
/// [Session.crystals]'ta.
///
/// Şimdilik telefonda tutulur; hesap kaydı (Supabase) gelince oraya taşınır.
library;

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'inventory_sync.dart';

class Wallet extends ChangeNotifier {
  Wallet._();

  static final Wallet instance = Wallet._();

  static const _akceKey = 'wallet_akce';
  static String _oreKey(HeroElement e) => 'wallet_ore_${e.name}';

  int _akce = 0;
  final Map<HeroElement, int> _ore = {};
  bool _loaded = false;

  int get akce => _akce;
  int oreOf(HeroElement e) => _ore[e] ?? 0;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _akce = prefs.getInt(_akceKey) ?? 0;
      for (final e in HeroElement.values) {
        _ore[e] = prefs.getInt(_oreKey(e)) ?? 0;
      }
    } catch (_) {
      return;
    }
    notifyListeners();
  }

  Future<void> addAkce(int n) async {
    if (n == 0) return;
    // Not: `1 << 40` gibi bir üst sınır web'de 0'a döner (JS 32 bit
    // kaydırma); akçe yalnız alttan sınırlanır.
    _akce = _akce + n < 0 ? 0 : _akce + n;
    notifyListeners();
    await _save();
  }

  /// Yeterliyse harcar.
  Future<bool> spendAkce(int n) async {
    if (_akce < n) return false;
    _akce -= n;
    notifyListeners();
    await _save();
    return true;
  }

  /// Akçe ve cevheri birlikte harcar; biri yetmezse hiçbirini harcamaz.
  Future<bool> spend({
    int akce = 0,
    Map<HeroElement, int> ore = const {},
  }) async {
    if (!canAfford(akce: akce, ore: ore)) return false;
    _akce -= akce;
    for (final e in ore.entries) {
      _ore[e.key] = oreOf(e.key) - e.value;
    }
    notifyListeners();
    await _save();
    return true;
  }

  bool canAfford({int akce = 0, Map<HeroElement, int> ore = const {}}) =>
      _akce >= akce && ore.entries.every((e) => oreOf(e.key) >= e.value);

  Future<void> addOre(Map<HeroElement, int> ore) async {
    if (ore.isEmpty) return;
    for (final e in ore.entries) {
      _ore[e.key] = oreOf(e.key) + e.value;
    }
    notifyListeners();
    await _save();
  }

  /// Sunucudaki toplamı yazar ([InventorySync]); yeniden bildirim yapmaz.
  void applyServer(int akce, Map<HeroElement, int> ore) {
    if (akce == _akce && ore.entries.every((e) => oreOf(e.key) == e.value)) {
      return;
    }
    _akce = akce;
    _ore.addAll(ore);
    notifyListeners();
    _save();
  }

  Future<void> _save() async {
    InventorySync.instance.markDirty();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_akceKey, _akce);
      for (final e in HeroElement.values) {
        await prefs.setInt(_oreKey(e), oreOf(e));
      }
    } catch (_) {
      // Kayıt yapılamazsa yalnız bu oturumda geçerli kalır.
    }
  }

  @visibleForTesting
  void debugReset() {
    _akce = 0;
    _ore.clear();
    _loaded = false;
    notifyListeners();
  }
}
