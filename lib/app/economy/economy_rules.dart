/// Ekonominin sayıları (Murat 19 Ara, "Ekonomiyi tasarla" thread'i).
///
/// Kesin kararlar: 10 parça kahramanı açar; kademe yolu 5 yıldız, yıldız
/// başına 10 (2. kademeye), 20 (3. kademeye), 30 (3. kademeden sonra) parça;
/// kademe için yıldızlarla birlikte seviye 20/50 ve kam kapısı aranır; parça
/// role göre olasılıkla rastgele düşer; cevher yenilen rakibin elementinden
/// gelir. Akçe miktarları ve ganimet adetleri GEÇİCİ (denge tablosu
/// hazırlanınca güncellenecek).
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

abstract final class EconomyRules {
  /// Kahramanı açan parça (yan hikaye de bu kadar parçaya denk).
  static const unlockShards = 10;

  /// Toplam yıldız: iki kademe yolu + 3. kademeden sonraki 5 yıldız.
  static const maxStars = Rules.starsPerTier * 3;

  /// [star]. yıldızın (1-15) parça bedeli.
  static int starShardCost(int star) =>
      switch ((star - 1) ~/ Rules.starsPerTier) {
        0 => 10,
        1 => 20,
        _ => 30,
      };

  /// [star]. yıldızın akçe bedeli; yükseldikçe artar. GEÇİCİ.
  static int starAkceCost(int star) => 150 * star;

  /// [star]. yıldızı doldurmak için gereken sahip olunan kademe: 2. kademe
  /// yolu (1-5) 1. kademede, 3. kademe yolu (6-10) 2. kademede, ek yıldızlar
  /// (11-15) 3. kademede doldurulur.
  static int tierNeededForStar(int star) =>
      (star - 1) ~/ Rules.starsPerTier + 1;

  /// [tier]. kademe için dolu olması gereken yıldız.
  static int starsForTier(int tier) => Rules.starsPerTier * (tier - 1);

  /// 3. kademeden sonraki ek yıldızlar (0-5).
  static int bonusStars(int stars) =>
      max(0, min(Rules.starsPerTier, stars - Rules.starsPerTier * 2));

  /// Rastgele parçada rolün ağırlığı (Murat 19 Ara: role göre olasılık;
  /// Önder nadir).
  static int roleWeight(Role r) => switch (r) {
    Role.onder => 10,
    Role.vurucu => 30,
    Role.kalkan => 30,
    Role.yardimci => 30,
  };

  /// Savaş başına rastgele parça adedi. GEÇİCİ.
  static const winShards = 3;
  static const lossShards = 1;

  /// Savaş başına akçe. GEÇİCİ.
  static const winAkce = 120;
  static const lossAkce = 40;

  /// Yenilen her rakip kahramandan kendi elementinde düşen cevher (en az,
  /// en çok). GEÇİCİ.
  static const oreMin = 1;
  static const oreMax = 3;
}
