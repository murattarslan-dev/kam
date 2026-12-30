/// Savaş kurallarının sayıları. Denge testlerinden sonra burada ayarlanır.
/// Kaynak: "Kam savaş kuralları v3" belgesi.
abstract final class Rules {
  static const fieldSlots = 3;
  static const benchSize = 2;

  static const maxRounds = 30;

  /// Can yüzdeleri farkı bundan azsa berabere (yüzde puanı).
  static const drawMarginPercent = 5.0;

  static const startingKut = 8;
  static const secondPlayerBonusKut = 1;
  static const kutPerSira = 1;
  static const kutPerKill = 2;
  static const kutCap = 20;

  // Biriktirme ödülleri (Murat 18 Ara: biriktirmek ödüllendirilsin).

  /// Sıra başında elinde en az bu kadar Kut olan +[kutInterest] ek Kut
  /// kazanır (biriktirme faizi).
  static const kutInterestThreshold = 8;
  static const kutInterest = 1;

  /// Elde tutulan her Kut, sahadaki dostların düşmana verdiği hasarı bu
  /// oranda artırır ve düşmandan aldığı hasarı bu oranda azaltır.
  static const kutPowerPerKut = 0.015;

  /// Kut gücünün oyuncuya söylendiği eşikler (yalnız bildirim).
  static const kutPowerCues = [10, 15, 20];

  static const evolveCostTier2 = 3;
  static const evolveCostTier3 = 3;

  /// Yıldız (Murat 19 Ara): her kademe yolunda 5 yıldız, her DOLAN yıldız
  /// statlara +%4. Savaşta evrimleşen kahraman o kademenin yıldızlarının
  /// statını açar: 2. kademe +%20, 3. kademe +%40. Sahip olunan kademenin
  /// üstünde doldurulmuş yıldızlar ([UnitSetup.bonusStars], 0-5: 1. kademede
  /// 2. kademe yolu, 2. kademede 3. kademe yolu, 3. kademede ek yıldızlar)
  /// hemen stat verir, ama yalnız sahip olunan kademede (Unit.stats).
  static const starsPerTier = 5;
  static const starStatBonus = 0.04;

  /// [tier] kademesindeki stat çarpanı (1. kademe = 1). [bonusStars] yalnız
  /// sahip olunan kademe için verilmeli.
  static double tierStatFactor(int tier, {int bonusStars = 0}) =>
      1 +
      starStatBonus *
          (starsPerTier * (tier - 1) + bonusStars.clamp(0, starsPerTier));

  static const baseCritChance = 0.03;

  /// Kenara çekilen kahraman bu kadar kendi sırası dinlenince geri döner.
  static const restSiraToReturn = 2;

  /// Dinlenirken her kendi sırasında maks canın bu oranı kadar iyileşir.
  static const restHealPercent = 0.02;

  /// Çekilmeye izin vermeyenin kalan tek kahramanının can oranı.
  static const retreatDenyHpPercent = 0.03;

  /// Çekilene izin vermeyip saldırmayı seçen cezaya bu olasılıkla uğrar
  /// (Murat 17 Ara); olasılık paylaşılan tohumdan çekilir, iki cihazda aynı.
  /// Gizli kural: olasılık hiçbir oyuncu metninde geçmez (Murat 30 Ara).
  static const retreatDenyPunishChance = 0.35;

  /// Çekilene izin veren (bağışlayan) taraf, bağışlamadan sonraki bu süre
  /// içinde aynı rakiple yeniden savaşırsa töre cezasından muaftır
  /// (BattleSetup.toreExempt; Murat 18 Ara: takvim günü değil, 24 saat).
  static const toreExemptWindow = Duration(hours: 24);

  /// Bir sırada en fazla bu kadar kenara çekme (takas dahil).
  static const withdrawalsPerSira = 1;

  /// Sırayı rakibe veren tarafın gizli kritik şansı (ıska aynı kalır).
  static const gentlemanCritChance = 0.05;
  static const baseMissChance = 0.03;
  static const critMultiplier = 1.5;

  /// Zamanlama halkası (Murat 30 Ara): oyuncunun kritiğinin çarpanı, yüzde
  /// olarak. Halka en genişken dokununca en az, en darken en çok; dokunmazsa
  /// (ve botta) [critMultiplier].
  static const critRingMin = 150;
  static const critRingMax = 250;

  static const elementStrong = 1.5;
  static const elementWeak = 0.5;
  static const elementFeedBonus = 0.20;

  // Hikaye savaşlarının ortak hamleleri ve ağır darbe (Murat 24 Ara).

  /// Güçlü vuruş: saldırı bu kadar Kut'la, bu oranda fazla hasar verir.
  static const powerStrikeCost = 2;
  static const powerStrikeBonus = 0.8;

  /// Siper: saldırı yerine; rakibin sonraki sırasında gelen hasar azalır.
  static const guardCost = 2;
  static const guardReduction = 0.6;

  /// Ağır darbe: rakip [heavyFirstRound]. turda ve sonra her [heavyEvery]
  /// turda bir hazırlanır, kendi sırası başında indirir.
  static const heavyFirstRound = 2;
  static const heavyEvery = 3;
  static const heavyMultiplier = 2.5;

  /// Darbeyi bozmak için gereken hasar: ekibin düz saldırı toplamının katı.
  static const heavyBreakFactor = 1.6;

  static bool heavyDue(int round) =>
      round >= heavyFirstRound && (round - heavyFirstRound) % heavyEvery == 0;

  /// Üst üste bu kadar sıra süreden kaçıran çekilmiş sayılır.
  static const timeoutsToForfeit = 2;

  // Takım erdem ve kusurları.
  static const yeraltiLowHpThreshold = 0.5;
  static const yeraltiGozuKaraBonus = 0.25;
  static const yeraltiOfkeChance = 0.10;
  static const yerTevazuReduction = 0.15;
  static const gokBilgelikDiscount = 1;
  static const gokKibirDefensePenalty = 0.25;

  /// Arçura'nın Ağaç Boyu pasifinin can eşiği.
  static const sizeShiftThreshold = 0.5;

  /// Doymayan Ağız yığınının üst sınırı.
  static const killStackMax = 5;

  /// Kesilen Baş eşikleri (can oranı).
  static const headThresholds = [0.75, 0.5, 0.25];

  /// Ay her bu kadar turda bir dolar (dolunay turu: tur % moonCycle == 0).
  static const moonCycle = 4;

  static int evolveCost(int toTier) =>
      toTier == 2 ? evolveCostTier2 : evolveCostTier3;
}
