/// Kahraman parçaları ve yıldızlar (Murat 19 Ara).
///
/// - Bütün kahramanların parçaları düşer; 10 parça biriken kahraman kendi
///   kendine açılır (parçalar harcanır). Yan hikaye bu 10 parçaya denktir.
/// - Açık kahramanın sonraki parçaları yıldız doldurmaya gider: oyuncu
///   parça + akçe harcayıp yıldızı doldurur. Kademe yolları sırayla açılır
///   ([EconomyRules.tierNeededForStar]).
///
/// Şimdilik telefonda tutulur; hesap kaydı (Supabase) gelince oraya taşınır.
library;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../economy/economy_rules.dart';
import '../economy/inventory_sync.dart';
import '../economy/wallet.dart';

/// Yıldız doldurulamama nedeni.
enum StarBlock { maxed, tierLocked, shards, akce }

class HeroShards extends ChangeNotifier {
  HeroShards._();

  static final HeroShards instance = HeroShards._();

  static const _shardsKey = 'hero_shards';
  static const _starsKey = 'hero_stars';
  static const _unlockedKey = 'hero_unlocked';
  static const _tiersKey = 'hero_tiers';

  final Map<String, int> _shards = {};
  final Map<String, int> _stars = {};
  final Set<String> _unlocked = {};
  final Map<String, int> _tiers = {};
  bool _loaded = false;

  /// Elde duran (harcanmamış) parça.
  int shardsOf(String id) => _shards[id] ?? 0;

  /// Elinde parça kaydı olan kahramanlar.
  Iterable<String> get shardIds => _shards.keys;

  /// Sunucudaki parça toplamını yazar ([InventorySync]). Sahip olunmayan
  /// kahramanın parçası 10'a ulaştıysa kahraman açılır (parçalar düşer;
  /// fark sunucuya ayrıca bildirilir). Açılanları döndürür.
  Set<String> applyServer(
    Map<String, int> shards, {
    required bool Function(String id) owned,
  }) {
    final opened = <String>{};
    var changed = false;
    for (final id in {..._shards.keys, ...shards.keys}) {
      var n = shards[id] ?? 0;
      if (n >= EconomyRules.unlockShards &&
          !owned(id) &&
          !_unlocked.contains(id)) {
        n -= EconomyRules.unlockShards;
        _unlocked.add(id);
        opened.add(id);
      }
      if (shardsOf(id) != n) {
        _shards[id] = n;
        changed = true;
      }
    }
    if (changed || opened.isNotEmpty) {
      notifyListeners();
      _save();
    }
    return opened;
  }

  /// Dolu yıldız (0-15).
  int starsOf(String id) => _stars[id] ?? 0;

  /// Oyuncunun "Kademe atlat" ile çıktığı kademe (1-3; Murat 19 Ara:
  /// koşullar dolunca kademe düğmeyle atlanır).
  int promotedOf(String id) => _tiers[id] ?? 1;

  /// Kademe atlatır (koşulları çağıran denetler).
  Future<void> promote(String id, int tier) async {
    if (tier <= promotedOf(id)) return;
    _tiers[id] = tier.clamp(1, 3);
    notifyListeners();
    await _save();
  }

  /// Parçayla açılmış mı.
  bool unlocked(String id) => _unlocked.contains(id);

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _shards
        ..clear()
        ..addAll(_decode(prefs.getStringList(_shardsKey)));
      _stars
        ..clear()
        ..addAll(_decode(prefs.getStringList(_starsKey)));
      _unlocked
        ..clear()
        ..addAll(prefs.getStringList(_unlockedKey) ?? const []);
      _tiers
        ..clear()
        ..addAll(_decode(prefs.getStringList(_tiersKey)));
    } catch (_) {
      return;
    }
    notifyListeners();
  }

  /// Parça ekler. [owned]: kahramana zaten sahip olunuyor mu (yan hikaye,
  /// test aracı); sahip olunmayan kahraman 10 parçada açılır. Açılan
  /// kahramanları döndürür. Kayıt arka planda yapılır.
  Set<String> add(
    Map<String, int> shards, {
    required bool Function(String id) owned,
  }) {
    final opened = <String>{};
    for (final e in shards.entries) {
      if (e.value <= 0) continue;
      var n = shardsOf(e.key) + e.value;
      if (!owned(e.key) && !_unlocked.contains(e.key)) {
        if (n >= EconomyRules.unlockShards) {
          n -= EconomyRules.unlockShards;
          _unlocked.add(e.key);
          opened.add(e.key);
        }
      }
      _shards[e.key] = n;
    }
    notifyListeners();
    _save();
    return opened;
  }

  /// Elde duran parçadan [n] tanesini harcar (Pazar takası); yetmezse
  /// hiçbirini harcamaz.
  Future<bool> spendShards(String id, int n) async {
    if (n <= 0) return true;
    if (shardsOf(id) < n) return false;
    _shards[id] = shardsOf(id) - n;
    notifyListeners();
    await _save();
    return true;
  }

  /// Sonraki yıldız neden doldurulamıyor (null: doldurulabilir).
  /// [ownedTier]: seviye ve kam kapısı dahil, yıldızlar hariç ulaşılan
  /// kademe değil; yıldızlar dahil sahip olunan kademe.
  StarBlock? blockFor(String id, {required int ownedTier}) {
    final next = starsOf(id) + 1;
    if (next > EconomyRules.maxStars) return StarBlock.maxed;
    if (ownedTier < EconomyRules.tierNeededForStar(next)) {
      return StarBlock.tierLocked;
    }
    if (shardsOf(id) < EconomyRules.starShardCost(next)) {
      return StarBlock.shards;
    }
    if (Wallet.instance.akce < EconomyRules.starAkceCost(next)) {
      return StarBlock.akce;
    }
    return null;
  }

  /// Sonraki yıldızı parça + akçe harcayarak doldurur.
  Future<bool> fillStar(String id, {required int ownedTier}) async {
    if (blockFor(id, ownedTier: ownedTier) != null) return false;
    final next = starsOf(id) + 1;
    if (!await Wallet.instance.spendAkce(EconomyRules.starAkceCost(next))) {
      return false;
    }
    _shards[id] = shardsOf(id) - EconomyRules.starShardCost(next);
    _stars[id] = next;
    notifyListeners();
    await _save();
    return true;
  }

  /// Test aracı: yıldızı doğrudan ayarlar.
  Future<void> debugSetStars(String id, int stars) async {
    _stars[id] = stars.clamp(0, EconomyRules.maxStars);
    notifyListeners();
    await _save();
  }

  static Map<String, int> _decode(List<String>? raw) {
    final out = <String, int>{};
    for (final s in raw ?? const <String>[]) {
      final i = s.lastIndexOf('=');
      if (i <= 0) continue;
      final v = int.tryParse(s.substring(i + 1));
      if (v != null) out[s.substring(0, i)] = v;
    }
    return out;
  }

  static List<String> _encode(Map<String, int> m) => [
    for (final e in m.entries) '${e.key}=${e.value}',
  ];

  Future<void> _save() async {
    InventorySync.instance.markDirty();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_shardsKey, _encode(_shards));
      await prefs.setStringList(_starsKey, _encode(_stars));
      await prefs.setStringList(_unlockedKey, _unlocked.toList());
      await prefs.setStringList(_tiersKey, _encode(_tiers));
    } catch (_) {
      // Kayıt yapılamazsa yalnız bu oturumda geçerli kalır.
    }
  }

  @visibleForTesting
  void debugReset() {
    _shards.clear();
    _stars.clear();
    _unlocked.clear();
    _tiers.clear();
    _loaded = false;
    notifyListeners();
  }
}
