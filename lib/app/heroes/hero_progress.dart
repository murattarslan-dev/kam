/// Kahramanın kalıcı gelişimini (seviye, kam kapısı, uyum, can) savaşa
/// giriş kurulumuna çeviren tek yer. Kurallar ortak pakette
/// (packages/kam_core PlayerData), veri sunucuda; burası okur.
library;

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';

import '../server/game_server.dart';
import 'hero_shards.dart';

abstract final class HeroProgress {
  static Listenable get listenable => GameServer.instance;

  /// Veri açılışta sunucudan okunur (AppSession.start).
  static Future<void> loadAll() async {}

  static GameServer get _s => GameServer.instance;

  static bool owns(String id) => _s.data.owns(id);

  /// Listede tanınır mı; değilse karanlık siluet görünür.
  static bool revealed(String id) => _s.data.revealed(id);

  /// 10 parçası ve hikaye şartı tamam: oyuncu "Kahramanı aç" ile açabilir.
  static bool canOpen(String id) => _s.data.canOpen(id);

  /// Açılmayı ya da kademe atlamayı bekliyor mu (rozet).
  static bool ready(String id) => _s.data.heroReady(id);

  static int get readyCount => _s.data.readyHeroCount;

  static int level(String id) => _s.data.levelOf(id);

  /// Dolu yıldız (0-15).
  static int stars(String id) => _s.data.starsOf(id);

  /// Sahip olunan kademenin üstünde doldurulmuş yıldızlar (0-5); yalnız
  /// sahip olunan kademede stat verir.
  static int bonusStars(String id) => _s.data.bonusStarsOf(id);

  /// Koşulları (yıldız + kahraman seviyesi + kam kapısı) dolan en yüksek
  /// kademe.
  static int eligibleTier(String id) => _s.data.eligibleTier(id);

  /// Sahip olunan kademe: koşullar dolunca oyuncu "Kademe atlat" ile çıkar
  /// (Murat 19 Ara).
  static int ownedTier(String id) => _s.data.ownedTier(id);

  /// "Kademe atlat" düğmesi açık mı: koşullar dolmuş, kademe atlanmamış.
  static bool canPromote(String id) => _s.data.canPromote(id);

  /// Kademenin hikaye şartı doldu mu (1: kahramanın açılması).
  static bool storyAllows(String id, int tier) => _s.data.storyAllows(id, tier);

  static Future<bool> promote(String id) => HeroShards.instance.promote(id);

  /// Seviye, uyum ve takılı Töz'ler (saldırı/can) dahil 1. kademe statları.
  static Stats baseStats(HeroDef def, {int? tier}) =>
      _s.data.baseStats(def, _s.now(), tier: tier);

  /// Savaş dışındaki en yüksek can (1. kademe).
  static int maxHp(HeroDef def) => baseStats(def).hp;

  static int hp(HeroDef def) => _s.data.hpOf(def.id, maxHp(def), _s.now());

  static double hpRatio(HeroDef def) => _s.data.hpRatio(def, _s.now());

  /// Oyuncunun kahramanının savaş kurulumu.
  static UnitSetup unitSetup(HeroDef def) => _s.data.unitSetup(def, _s.now());
}
