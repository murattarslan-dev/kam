/// Ekonominin sayıları (Murat 19 Ara, "Ekonomiyi tasarla" thread'i).
///
/// Kesin kararlar: 10 parça ve hikaye şartı (PlayerData.storyAllows) kahramanı
/// açılabilir yapar (oyuncu açar); kademe yolu 5 yıldız, yıldız başına
/// 10 (2. kademeye), 20 (3. kademeye), 30 (3. kademeden sonra) parça;
/// kademe için yıldızlarla birlikte seviye 20/50 ve kam kapısı aranır; parça
/// role göre olasılıkla rastgele düşer; cevher yenilen rakibin elementinden
/// gelir. Sayılar Murat'ın onayladığı denge tablosundan (19 Ara 12:38).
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

  /// [star]. yıldızın akçe bedeli: 1-5 → 200..600 (toplam 2.000), 6-10 →
  /// 800..1.600 (6.000), 11-15 → 2.000..4.000 (15.000).
  static int starAkceCost(int star) {
    final i = (star - 1) % Rules.starsPerTier;
    return switch ((star - 1) ~/ Rules.starsPerTier) {
      0 => 200 + 100 * i,
      1 => 800 + 200 * i,
      _ => 2000 + 500 * i,
    };
  }

  /// [star]. yıldızı doldurmak için gereken sahip olunan kademe: 2. kademe
  /// yolu (1-5) 1. kademede, 3. kademe yolu (6-10) 2. kademede, ek yıldızlar
  /// (11-15) 3. kademede doldurulur.
  static int tierNeededForStar(int star) =>
      (star - 1) ~/ Rules.starsPerTier + 1;

  /// [tier]. kademe için dolu olması gereken yıldız.
  static int starsForTier(int tier) => Rules.starsPerTier * (tier - 1);

  /// Sahip olunan [ownedTier]'ın üstünde doldurulmuş yıldızlar (0-5). Her
  /// dolan yıldız hemen stat verir (Murat 19 Ara); 1. kademedeki kahramanın
  /// 3 yıldızı statlara +%12 olarak yansır.
  static int bonusStars(int stars, int ownedTier) => max(
    0,
    min(Rules.starsPerTier, stars - Rules.starsPerTier * (ownedTier - 1)),
  );

  /// Rastgele parçada rolün ağırlığı (Murat 19 Ara: role göre olasılık;
  /// Önder nadir).
  static int roleWeight(Role r) => switch (r) {
    Role.onder => 10,
    Role.vurucu => 30,
    Role.kalkan => 30,
    Role.yardimci => 30,
  };

  /// Savaş başına rastgele parça adedi.
  static const winShards = 3;
  static const lossShards = 1;

  /// Savaş başına akçe.
  static const winAkce = 100;
  static const lossAkce = 30;

  /// Galibiyette yenilen her rakip kahramandan kendi elementinde düşen
  /// cevher (en az, en çok); yenilgide cevher yok.
  static const oreMin = 1;
  static const oreMax = 2;

  /// PvP'de akçe ve cevher çarpanı.
  static const pvpFactor = 1.5;

  /// Hikaye bölümünü ilk kez bitirme ve yan hikayeyi tamamlama ödülü (yan
  /// hikaye ayrıca bölüm başına [sideStoryShards] parça).
  static const chapterAkce = 500;
  static const sideStoryAkce = 1000;

  /// Her yan hikaye bölümünün verdiği kendi kahramanının parçası (Murat
  /// 25 Ara; önce 2 idi).
  static const int sideStoryShards = 3;

  /// Pazar: her gün değişen bir kahramanın parçası, günde en çok 5, tanesi
  /// 150 akçe.
  static const marketDailyShards = 5;
  static const marketShardPrice = 150;

  /// Pazar takası (Murat 20 Ara: her şey her şeyle, belli bir bedelle;
  /// araştırmalar bedeli azaltır). Değerler akçe cinsinden: cevher 30,
  /// parça 150 (Pazar parça fiyatı), Önder parçası düşme olasılığı üçte bir
  /// olduğu için 450. Bedel verilen değerin %30'u; araştırmalar en çok
  /// %10'a indirebilir.
  static const tradeOreValue = 30;
  static const tradeShardValue = marketShardPrice;
  static const tradeOnderShardValue = marketShardPrice * 3;
  static const tradeFee = 0.30;
  static const tradeFeeMin = 0.10;

  /// Pazar rafları (Murat 20 Ara; takastan ucuz): 10 cevher 250 akçe
  /// (takasta ~430), günde 3; kendi elementinin 6 cevheriyle 1 parça
  /// (Önder 18), günde 2; 10 cevher satışı 250 akçe, günde 3.
  static const shelfOreBundle = 10;
  static const shelfOreBundlePrice = 250;
  static const shelfOreLimit = 3;
  static const shelfShardOre = 6;
  static const shelfShardOreLimit = 2;

  /// Günlük ücretsiz sandık (24 saatte bir).
  static const dailyChestAkce = 300;
  static const dailyChestShards = 5;
  static const dailyChestChoiceShards = 1;

  /// Ödüllü reklamla günde alınan ek günlük sandık.
  static const adChestsPerDay = 1;

  /// [k]. araştırma düğümünün bedeli (k 0'dan; her düğüm öncekinden pahalı).
  static int researchAkce(int k) => (500 * pow(1.15, k)).round();
  static int researchOre(int k) => (10 * pow(1.12, k)).round();

  /// Kristalle can doldurma (Murat 19 Ara: sabit değil, dolacak can kadar):
  /// kendiliğinden dolması 1 dakika sürecek can başına 1 kristal, en az 1.
  static int crystalForHeal(int missingHp, {required double regenPerSecond}) {
    if (missingHp <= 0) return 0;
    return max(1, (missingHp / (regenPerSecond * 60)).ceil());
  }

  /// Kristal fiyatları (taslak; satış açılınca kesinleşir).
  static const crystalValuableChest = 100;

  /// Parça kesesi (Murat 29 Ara; eski 300 kristallik kahraman paketinin
  /// yerine): kesenin kapsamından seçilen bir kahramanın parçası. Raflara
  /// rastgele [shelfPouches] kese gelir; takım ve sınıf keseleri daha dar
  /// seçim karşılığında biraz daha fazla parça verir. Kahramanı açmak yine
  /// hikaye şartı ister.
  static const crystalPouch = 150;
  static const shelfPouches = 3;
  static const pouchShards = 10;
  static const pouchOnderShards = 5;
  static const groupPouchShards = 12;
  static const groupPouchOnderShards = 6;

  /// Rafları yenileme (Murat 29 Ara): kahraman, cevherler ve keseler değişir;
  /// kristal yettiği sürece sınırsız.
  static const crystalShelfRefresh = 20;

  /// Kristal Mağazası (Murat 29 Ara, DENEME): "güç satılmaz" kuralına
  /// bilerek aykırı. false yapılıp master'a alınınca sunucu satışı reddeder ve
  /// sekme kurulu uygulamalarda da kaybolur; yeni paket gerekmez.
  static const crystalShopOpen = true;

  /// Günün üç kahramanının parça paketi: günde birer kez.
  static const shopHeroes = 3;
  static const shopPackPrice = 240;
  static const shopPackShards = 20;
  static const shopPackOnderShards = 10;
}
