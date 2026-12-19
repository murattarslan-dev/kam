/// Oyuncunun sahip olduğu kahramanlar (Murat 18 Ara): oyuna kahramansız
/// başlanır. Kahraman yan hikayesi bitince ya da 10 parçası birikince
/// (Murat 19 Ara; yan hikaye 10 parçaya denk) kazanılır; test aracı
/// hepsini birden verebilir.
///
/// Şimdilik telefonda tutulur; hesap kaydı (Supabase) gelince oraya taşınır.
library;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../story/story_map_data.dart';
import 'hero_shards.dart';
import '../story/story_progress.dart';

class HeroCollection extends ChangeNotifier {
  HeroCollection._() {
    StoryProgress.instance.addListener(notifyListeners);
    HeroShards.instance.addListener(notifyListeners);
  }

  static final HeroCollection instance = HeroCollection._();

  static const _grantedKey = 'heroes_granted';
  static const _allKey = 'heroes_debug_all';

  final Set<String> _granted = {};
  bool _debugAll = false;
  bool _loaded = false;

  /// Test aracı: bütün kahramanlar verilmiş mi.
  bool get debugAll => _debugAll;

  bool owns(String id) {
    if (_debugAll || _granted.contains(id)) return true;
    // Murat 19 Ara: 10 parça kahramanı açar.
    if (HeroShards.instance.unlocked(id)) return true;
    for (final s in sideStories) {
      if (s.id == id &&
          StoryProgress.instance.sideState(s) == SideStoryState.done) {
        return true;
      }
    }
    return false;
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    await StoryProgress.instance.load();
    await HeroShards.instance.load();
    try {
      final prefs = await SharedPreferences.getInstance();
      _granted
        ..clear()
        ..addAll(prefs.getStringList(_grantedKey) ?? const []);
      _debugAll = prefs.getBool(_allKey) ?? false;
    } catch (_) {
      return;
    }
    notifyListeners();
  }

  /// Hikaye ya da etkinlik bir kahraman verir.
  Future<void> grant(String id) async {
    if (!_granted.add(id)) return;
    notifyListeners();
    await _save();
  }

  Future<void> setDebugAll(bool value) async {
    _debugAll = value;
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_grantedKey, _granted.toList());
      await prefs.setBool(_allKey, _debugAll);
    } catch (_) {
      // Kayıt yapılamazsa yalnız bu oturumda geçerli kalır.
    }
  }

  @visibleForTesting
  void debugReset() {
    _granted.clear();
    _debugAll = false;
    _loaded = false;
    notifyListeners();
  }
}
