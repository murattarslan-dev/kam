/// Kahramanın kalıcı gelişimini (seviye, kam kapısı, uyum, can) savaşa
/// giriş kurulumuna çeviren tek yer.
library;

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';

import '../economy/economy_rules.dart';
import '../economy/wallet.dart';
import '../economy/toz_gear.dart';
import 'hero_bond.dart';
import 'hero_collection.dart';
import 'hero_health.dart';
import 'hero_shards.dart';
import 'hero_xp.dart';
import 'kam_level.dart';

abstract final class HeroProgress {
  static Listenable get listenable => Listenable.merge([
    HeroXp.instance,
    KamProgress.instance,
    HeroBond.instance,
    HeroHealth.instance,
    HeroCollection.instance,
    HeroShards.instance,
    Wallet.instance,
    TozForge.instance,
  ]);

  static Future<void> loadAll() => Future.wait([
    HeroXp.instance.load(),
    KamProgress.instance.load(),
    HeroBond.instance.load(),
    HeroHealth.instance.load(),
    HeroCollection.instance.load(),
    HeroShards.instance.load(),
    Wallet.instance.load(),
    TozForge.instance.load(),
  ]);

  static bool owns(String id) => HeroCollection.instance.owns(id);

  static int level(String id) => HeroXp.instance.levelOf(id);

  /// Dolu yıldız (0-15).
  static int stars(String id) => HeroShards.instance.starsOf(id);

  /// 3. kademeden sonraki ek yıldızlar (0-5).
  static int bonusStars(String id) => EconomyRules.bonusStars(stars(id));

  /// Koşulları (yıldız + kahraman seviyesi + kam kapısı) dolan en yüksek
  /// kademe.
  static int eligibleTier(String id) => ownedTierFor(
    heroLevel: level(id),
    kamLevel: KamProgress.instance.level,
    stars: stars(id),
  );

  /// Sahip olunan kademe: koşullar dolunca oyuncu "Kademe atlat" ile çıkar
  /// (Murat 19 Ara).
  static int ownedTier(String id) =>
      eligibleTier(id).clamp(1, HeroShards.instance.promotedOf(id));

  /// "Kademe atlat" düğmesi açık mı: koşullar dolmuş, kademe atlanmamış.
  static bool canPromote(String id) =>
      HeroShards.instance.promotedOf(id) < eligibleTier(id);

  static Future<void> promote(String id) =>
      HeroShards.instance.promote(id, HeroShards.instance.promotedOf(id) + 1);

  /// Seviye, uyum ve takılı Töz'ler (saldırı/can) dahil 1. kademe statları.
  static Stats baseStats(HeroDef def, {int? tier}) =>
      TozForge.instance.applyStats(
        def.baseStats
            .scaled(levelStatFactor(level(def.id)))
            .scaled(HeroBond.instance.statFactorOf(def.id)),
        def.id,
        tier ?? ownedTier(def.id),
      );

  /// Savaş dışındaki en yüksek can (1. kademe).
  static int maxHp(HeroDef def) => baseStats(def).hp;

  static int hp(HeroDef def) => HeroHealth.instance.hpOf(def.id, maxHp(def));

  static double hpRatio(HeroDef def) =>
      HeroHealth.instance.ratioOf(def.id, maxHp(def));

  /// Oyuncunun kahramanının savaş kurulumu. [tierOverride] test içindir.
  static UnitSetup unitSetup(HeroDef def, {int? tierOverride}) => UnitSetup(
    def: def,
    ownedTier: tierOverride ?? ownedTier(def.id),
    bonusStars: bonusStars(def.id),
    baseStats: baseStats(def, tier: tierOverride),
    // Motor en az 1 canla başlatır; 0 canlı kahraman seçimde engellenir.
    hpRatio: hpRatio(def),
    disobeyChance: HeroBond.instance.disobeyChanceOf(def.id),
    gear: TozForge.instance.gearOf(def.id, tierOverride ?? ownedTier(def.id)),
  );
}
