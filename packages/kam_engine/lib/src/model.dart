/// Savaşın değişmeyen tanımları: takımlar, elementler, kahraman şablonları,
/// pasifler ve Töz'ler.
library;

/// Takım kahramanın kişiliğini (erdem ve kusur) belirler, hasar çarpanı vermez.
/// Takımlar: Gök, Yer, Yeraltı (Murat 16 Ara, eski adı Kaos).
enum Team { gok, yer, yeralti }

/// Elementler hasar üstünlüğünü ve sinerjiyi belirler.
enum HeroElement { od, sub, toprak, agac, temur, yel }

enum Role { onder, vurucu, kalkan, yardimci }

/// Üstünlük döngüsü: Sub → Od → Temür → Ağaç → Toprak → Yel → Sub.
const Map<HeroElement, HeroElement> elementBeats = {
  HeroElement.sub: HeroElement.od,
  HeroElement.od: HeroElement.temur,
  HeroElement.temur: HeroElement.agac,
  HeroElement.agac: HeroElement.toprak,
  HeroElement.toprak: HeroElement.yel,
  HeroElement.yel: HeroElement.sub,
};

/// Besleme döngüsü: Yel → Od → Toprak → Temür → Sub → Ağaç → Yel.
/// Besleyen dost sahadayken beslenen daha güçlü vurur.
const Map<HeroElement, HeroElement> elementFeeds = {
  HeroElement.yel: HeroElement.od,
  HeroElement.od: HeroElement.toprak,
  HeroElement.toprak: HeroElement.temur,
  HeroElement.temur: HeroElement.sub,
  HeroElement.sub: HeroElement.agac,
  HeroElement.agac: HeroElement.yel,
};

class Stats {
  const Stats({required this.hp, required this.attack, required this.defense});

  final int hp;
  final int attack;
  final int defense;

  Stats scaled(double factor) => Stats(
    hp: (hp * factor).round(),
    attack: (attack * factor).round(),
    defense: (defense * factor).round(),
  );

  @override
  String toString() => 'Stats(hp: $hp, atk: $attack, def: $defense)';
}

/// Pasifin türü. Yeni pasifler hikayeleriyle birlikte eklenir.
enum PassiveKind {
  /// Kahraman sahadayken diğer dostların saldırısı artar; canı eşiğin
  /// altındaki dosta daha çok (Bozkurt: Kurt Yoldaşlığı).
  allyAttackAura,

  /// Düşman öldürünce o sırada bir saldırı hakkı daha (Bozkurt: Dişine Kan
  /// Değen). Değerler: [ek saldırının hasar artışı, zincir (1 = her
  /// öldürmede yeniden, 0 = sırada bir kez)].
  extraAttackOnKill,

  /// Rakibin her sırasında düşmandan aldığı ilk vuruşun hasarı azalır;
  /// kritik vuruşta işlemez (Tepegöz: Peri Yüzüğü). Değerler: [azaltma].
  firstHitReduction,

  /// Kahraman sahadayken kendisi dahil tüm dostların savunması artar
  /// (Dağ Hanı: Yolcu Taşı). Değerler: [savunma artışı].
  allyDefenseAura,

  /// Her kendi sırası başında canı (oranca) en düşük sahadaki dost, maks
  /// canının bir oranı kadar iyileşir (Şahmeran: Otların Dili). Değerler:
  /// [iyileşme].
  healLowestAlly,

  /// Canı eşiğin üstündeyken saldırısı artar, altındayken aldığı hasar
  /// azalır (Arçura: Ağaç Boyu). Değerler: [saldırı artışı, hasar azaltma].
  sizeShift,

  /// Düşman öldürünce takım ek Kut kazanır, kahraman iyileşir (Bayanay:
  /// Avın Payı). Değerler: [ek Kut, maks canın iyileşme oranı].
  killReward,

  /// Düşmandan gelen vuruşları bir olasılıkla savuşturur (Tulpar: Görünmez
  /// Kanat). Değerler: [olasılık].
  evade,

  /// Kendi sırası başında sahadaki en yüksek saldırılı dosta (kendisi hariç)
  /// o sıra için ek kritik şansı verir (Hüma: Devlet Gölgesi).
  /// Değerler: [ek kritik olasılığı].
  critAura,

  /// Rakip sırası boyunca kaybettiği canın bir oranını kendi sırası başında
  /// geri kazanır (Abra: Derin Su). Değerler: [oran].
  regenLost,

  /// Sahadayken dostlarına (kendisi dahil) gelen kritiklerin ek hasarı
  /// azalır (Talay Han: Dalga Yatıştıran). Değerler: [azalma oranı].
  critDampen,

  /// Her öldürmede saldırı savaş sonuna dek artar, [Rules.killStackMax]
  /// kez birikir (Yutpa: Doymayan Ağız). Değerler: [yığın başı artış].
  killStack,

  /// Canı her [Rules.headThresholds] eşiğinin altına ilk düşüşünde sahadaki
  /// dostlar savaş sonuna dek saldırı kazanır (Yelbegen: Kesilen Baş).
  /// Değerler: [saldırı artışı].
  woundRage,

  /// Savaşta ilk ölümünde kendi sonraki sırası başında maks canının bir
  /// oranıyla yeniden doğar (Semruk: Küllerinden Doğuş). Değerler: [can oranı].
  rebirth,

  /// Dolunay turunda kendisi ve sahadaki dostları daha az hasar alır
  /// (Yalçuk: Dolunay). Değerler: [hasar azaltma].
  fullMoonGuard,

  /// Sahadayken düşmanların aldığı şifa azalır (Al Karısı: Al Basması).
  /// Değerler: [azalma oranı].
  healCut,

  /// Aynı sırada başka bir dostun vurduğu düşmana fazla vurur (Itbarak:
  /// Sürü). Değerler: [hasar artışı].
  packHunt,

  /// Kendi sırası başında canı oranca en düşük dostu (kendisi hariç) rakibin
  /// sonraki sırası için korur (Kambar: Yılkı Piri). Değerler: [hasar azaltma].
  guardLowest,

  /// Boss pasifi: düşman bir kahraman düşünce maks canının bir oranını
  /// toplar ve sonraki vuruşu güçlenir (Erlik: Buraya İnen Benimdir).
  /// Değerler: [iyileşme oranı, sonraki vuruş artışı].
  soulHarvest,
}

class PassiveDef {
  const PassiveDef({
    required this.id,
    required this.kind,
    required this.valuesByTier,
    this.threshold = 0,
  });

  final String id;
  final PassiveKind kind;

  /// Kademe başına değerler (index 0 = 1. kademe). Türüne göre yorumlanır:
  /// allyAttackAura için [tüm dostlar, eşiğin altındaki dost];
  /// extraAttackOnKill için [ek saldırı hasar artışı, zincir];
  /// firstHitReduction için [azaltma].
  final List<List<double>> valuesByTier;

  /// Can oranı eşiği (0-1).
  final double threshold;

  List<double> valuesFor(int tier) =>
      valuesByTier[(tier - 1).clamp(0, valuesByTier.length - 1)];
}

/// [enemyResting]: rakibin kenara çekilmiş (sürgün olmayan) kahramanı.
enum TozTarget { none, enemy, ally, enemyResting }

/// Töz'ün tek bir etkisi.
sealed class TozEffect {
  const TozEffect();
}

/// Seçilen düşmana saldırının [multiplier] katı hasar.
class TozDamage extends TozEffect {
  const TozDamage({required this.multiplier, this.ignoreDefense = false});

  final double multiplier;
  final bool ignoreDefense;
}

/// Sahadaki tüm dostlara (kendisi dahil) saldırı yüzdesi, [sira] kendi sırası
/// boyunca.
class TozTeamAttackBuff extends TozEffect {
  const TozTeamAttackBuff({
    required this.percent,
    required this.sira,
    this.lowHpPercent,
    this.lowHpThreshold = 0,
  });

  final double percent;

  /// Canı [lowHpThreshold] oranının altındaki dosta bunun yerine bu oran.
  final double? lowHpPercent;
  final double lowHpThreshold;
  final int sira;
}

/// Töz'ü kullanan kahraman rakibin sonraki [enemySira] sırası boyunca
/// aldığı hasarı [reduction] oranında azaltır, vuranlara hasarın [reflect]
/// oranını yansıtır; [taunt] ise düşmanlar yalnız onu hedefleyebilir.
class TozSelfGuard extends TozEffect {
  const TozSelfGuard({
    required this.reduction,
    required this.reflect,
    required this.enemySira,
    this.taunt = false,
  });

  final double reduction;
  final double reflect;
  final int enemySira;
  final bool taunt;
}

/// Töz'ü kullanan kahraman en yüksek canının [percent] oranında iyileşir.
class TozSelfHeal extends TozEffect {
  const TozSelfHeal({required this.percent});

  final double percent;
}

/// Sahadaki tüm dostlar en yüksek canlarının [percent] oranında iyileşir.
class TozTeamHeal extends TozEffect {
  const TozTeamHeal({required this.percent});

  final double percent;
}

/// Rakibin Kut havuzundan en fazla [amount] Kut alır. Rakipte hiç Kut
/// yoksa seçilen düşmana saldırının [fallbackMultiplier] katı vurur
/// (Tepegöz: Haraç).
class TozStealKut extends TozEffect {
  const TozStealKut({required this.amount, required this.fallbackMultiplier});

  final int amount;
  final double fallbackMultiplier;
}

/// Rakibin sonraki [enemySira] sırası boyunca sahadaki dostlara gelen
/// düşman vuruşlarının [share] oranını Töz'ü kullanan üstlenir; kendi
/// savunması [defenseBonus] oranında artar (Tepegöz: Mağara Ağzı).
class TozCoverAllies extends TozEffect {
  const TozCoverAllies({
    required this.share,
    required this.defenseBonus,
    required this.enemySira,
  });

  final double share;
  final double defenseBonus;
  final int enemySira;
}

/// Sahadaki tüm düşmanlara saldırının [multiplier] katı hasar (Dağ Hanı:
/// Çığ).
class TozAreaDamage extends TozEffect {
  const TozAreaDamage({required this.multiplier});

  final double multiplier;
}

/// Rakibin sonraki [enemySira] sırası boyunca sahadaki tüm dostların aldığı
/// hasar [reduction] oranında azalır (Dağ Hanı: Dağın Sığınağı).
class TozTeamGuard extends TozEffect {
  const TozTeamGuard({required this.reduction, required this.enemySira});

  final double reduction;
  final int enemySira;
}

/// Seçilen düşman zehirlenir: [sira] kendi sırası boyunca her sırası
/// başında maks canının [percent] oranı kadar hasar alır; savunma ve
/// azaltma işlemez (Şahmeran: İlk Su).
class TozPoison extends TozEffect {
  const TozPoison({required this.percent, required this.sira});

  final double percent;
  final int sira;
}

/// Seçilen dost maks canının [percent] oranı kadar iyileşir.
class TozAllyHeal extends TozEffect {
  const TozAllyHeal({required this.percent});

  final double percent;
}

/// Seçilen dostun aldığı hasar rakibin sonraki [enemySira] sırası boyunca
/// [reduction] oranında azalır.
class TozAllyGuard extends TozEffect {
  const TozAllyGuard({required this.reduction, required this.enemySira});

  final double reduction;
  final int enemySira;
}

/// Seçilen düşman yolunu şaşırır: bir sonraki sırasındaki ilk saldırısı
/// kendi sahasından rastgele bir dosta gider (Arçura: Yol Şaşırtma).
class TozConfuse extends TozEffect {
  const TozConfuse();
}

/// Seçilen düşmana art arda [hits] kez saldırının [multiplier] katı;
/// her vuruşun kendi ıska/kritik şansı var (Arçura: Gıdıklama).
class TozMultiHit extends TozEffect {
  const TozMultiHit({required this.hits, required this.multiplier});

  final int hits;
  final double multiplier;
}

/// Seçilen düşman işaretlenir: [sira] kendi sırası boyunca bütün dostlar
/// ona [bonus] oranında fazla vurur (Bayanay: Av İzi).
class TozMark extends TozEffect {
  const TozMark({required this.bonus, required this.sira});

  final double bonus;
  final int sira;
}

/// Seçilen düşmana saldırının [multiplier] katı; hedefin canı
/// [threshold] oranının altındaysa [lowMultiplier] katı (Bayanay: Son Ok).
class TozExecute extends TozEffect {
  const TozExecute({
    required this.multiplier,
    required this.threshold,
    required this.lowMultiplier,
  });

  final double multiplier;
  final double threshold;
  final double lowMultiplier;
}

/// Seçilen dostun (kendisi olamaz) Töz bekleme süreleri sıfırlanır
/// (Merküt: Kut Taşıyan).
class TozResetCooldowns extends TozEffect {
  const TozResetCooldowns();
}

/// Töz'ü kullanan göğe yükselir: rakibin sonraki [enemySira] sırası
/// boyunca hedef alınamaz; indiği sıradaki ilk saldırısı [nextAttackBonus]
/// oranında güçlü vurur (Tulpar: Karanlıkta Kanat).
class TozTakeFlight extends TozEffect {
  const TozTakeFlight({required this.enemySira, required this.nextAttackBonus});

  final int enemySira;
  final double nextAttackBonus;
}

/// Seçilen dost rakibin sonraki [enemySira] sırası boyunca ölümcül bir
/// vuruşu bir kez 1 canla atlatır (Tulpar: Binicisini Kurtarır).
class TozDeathWard extends TozEffect {
  const TozDeathWard({required this.enemySira});

  final int enemySira;
}

/// Rakibin sonraki [enemySira] sırası boyunca kullananı vuran her düşman
/// lanetlenir: kendi sonraki [curseSira] sırası boyunca saldırısı
/// [attackDown] oranında düşer (Hüma: Kırk Gün).
class TozCurse extends TozEffect {
  const TozCurse({
    required this.attackDown,
    required this.enemySira,
    required this.curseSira,
  });

  final double attackDown;
  final int enemySira;
  final int curseSira;
}

/// Seçilen dostun sonraki [hits] isabetli vuruşu kesin kritik olur
/// (Hüma: Başa Konan Gölge).
class TozSureCrit extends TozEffect {
  const TozSureCrit({required this.hits});

  final int hits;
}

/// Seçilen düşman rakibin sonraki [sira] sırası boyunca saldıramaz, Töz
/// kullanamaz, sahadan çekilemez (Abra: Girdap).
class TozRoot extends TozEffect {
  const TozRoot({required this.sira});

  final int sira;
}

/// Rakibin kenara çekilmiş kahramanı sahaya geri çekilir, dinlenmesi bozulur.
/// Saha doluysa rakibin en son sürdüğü kahraman yedeğe döner (Abra: Dip
/// Akıntısı).
class TozPullBack extends TozEffect {
  const TozPullBack();
}

/// Kullanan maks canının [give] oranı kadar canını seçilen dosta verir, dost
/// bunun [ratio] katı iyileşir; canı [minHp] oranının altındaysa kullanılamaz
/// (Talay Han: Gelgit).
class TozTransfuse extends TozEffect {
  const TozTransfuse({
    required this.give,
    required this.ratio,
    required this.minHp,
  });

  final double give;
  final double ratio;
  final double minHp;
}

/// Sahadaki tüm dostlar rakibin sonraki [enemySira] sırası boyunca aldıkları
/// vuruşun [percent] oranını vurana yansıtır (Talay Han: Kabaran Deniz).
class TozTeamReflect extends TozEffect {
  const TozTeamReflect({required this.percent, required this.enemySira});

  final double percent;
  final int enemySira;
}

/// Seçilen düşmanın olumlu etkileri silinir, sonra saldırının
/// [multiplier] katı vurulur (Yutpa: Bir Lokma).
class TozDevour extends TozEffect {
  const TozDevour({required this.multiplier});

  final double multiplier;
}

/// Sahadaki tüm düşmanların saldırıları rakibin sonraki [enemySira] sırası
/// boyunca [missChance] olasılıkla ıskalar (Yutpa: Gün Tutulması).
class TozEclipse extends TozEffect {
  const TozEclipse({required this.missChance, required this.enemySira});

  final double missChance;
  final int enemySira;
}

/// Rakibin sonraki [enemySira] sırası boyunca dostlara gelen her isabetli
/// vuruşa kullanan, saldırısının [multiplier] katıyla karşılık verir
/// (Yelbegen: Yedi Ağız).
class TozCounter extends TozEffect {
  const TozCounter({required this.multiplier, required this.enemySira});

  final double multiplier;
  final int enemySira;
}

/// Seçilen dostun olumsuz etkileri silinir, maks canının [heal] oranı
/// iyileşir ve rakibin sonraki [enemySira] sırası boyunca hedef alınamaz
/// (Semruk: Yeraltından Taşıma).
class TozCarry extends TozEffect {
  const TozCarry({required this.heal, required this.enemySira});

  final double heal;
  final int enemySira;
}

/// Seçilen düşmanın savunması kendi [sira] sırası boyunca [percent] düşer
/// (Yalçuk: Hilal Boynuz).
class TozArmorBreak extends TozEffect {
  const TozArmorBreak({required this.percent, required this.sira});

  final double percent;
  final int sira;
}

/// Sahadaki tüm dostlar sonraki [sira] kendi sırası başında maks canlarının
/// [percent] oranı iyileşir (Yalçuk: Ay Işığı).
class TozRegen extends TozEffect {
  const TozRegen({required this.percent, required this.sira});

  final double percent;
  final int sira;
}

/// Seçilen düşmandan maks canının [percent] oranı kadar can sökülür
/// (savunmasız) ve canı oranca en düşük dosta verilir (Al Karısı: Ciğer
/// Çalma).
class TozDrain extends TozEffect {
  const TozDrain({required this.percent});

  final double percent;
}

/// Seçilen düşmanın Töz beklemeleri [cooldownAdd] sıra uzar ve kendi [sira]
/// sırası boyunca saldırısı [attackDown] düşer (Al Karısı: Gece Binişi).
class TozExhaust extends TozEffect {
  const TozExhaust({
    required this.cooldownAdd,
    required this.attackDown,
    required this.sira,
  });

  final int cooldownAdd;
  final double attackDown;
  final int sira;
}

/// Seçilen düşman kendi [sira] sırası boyunca kenara çekilemez, takas
/// edilemez (Itbarak: Diş Geçirme).
class TozHold extends TozEffect {
  const TozHold({required this.sira});

  final int sira;
}

/// Sahadaki tüm dostlar (kullanan dahil) seçilen düşmana kendi saldırılarının
/// [multiplier] katıyla birer kez vurur; saldırı hakkı harcanmaz (Itbarak:
/// Sürü Saldırısı).
class TozPackAttack extends TozEffect {
  const TozPackAttack({required this.multiplier});

  final double multiplier;
}

/// Seçilen düşman kendi sonraki [sira] sırası boyunca saldırı ve Töz'le
/// yalnız kullananı hedefleyebilir (Kambar: Kuruk).
class TozLasso extends TozEffect {
  const TozLasso({required this.sira});

  final int sira;
}

/// Sahadaki tüm düşmanların saldırısı kendi [sira] sırası boyunca
/// [attackDown] düşer (Kambar: Yılkı Akını).
class TozAreaWeaken extends TozEffect {
  const TozAreaWeaken({required this.attackDown, required this.sira});

  final double attackDown;
  final int sira;
}

/// Kahramana takılan Töz'lerin savaş etkileri (Murat 19 Ara): element
/// Töz'leri pasif değiştiriciler, takım Töz'ü elle kullanılan 3. Töz.
/// Saldırı ve can Töz'leri kurulumda [UnitSetup.baseStats]'a işlenir.
class TozGear {
  const TozGear({
    this.siraHeal = 0,
    this.damageTaken = 0,
    this.critBonus = 0,
    this.evade = 0,
    this.healBoost = 0,
    this.manual,
  });

  /// Kendi sırası başında en yüksek canının bu oranı kadar iyileşir.
  final double siraHeal;

  /// Düşmandan aldığı hasarın azalma oranı.
  final double damageTaken;

  /// Ek kritik olasılığı.
  final double critBonus;

  /// Düşman vuruşunu savuşturma olasılığı.
  final double evade;

  /// Aldığı şifaların artış oranı (Hayat Ağacı: Tepe Filizi).
  final double healBoost;

  /// Elle kullanılan takılı Töz (Töz 3); kademe şartı yok.
  final TozDef? manual;

  static const none = TozGear();

  String canonical() =>
      '$siraHeal,$damageTaken,$critBonus,$evade,${manual?.id ?? ''}'
      '${healBoost == 0 ? '' : ',$healBoost'}';
}

class TozDef {
  const TozDef({
    required this.id,
    required this.kutCost,
    required this.cooldown,
    required this.target,
    required this.effects,
  });

  final String id;
  final int kutCost;

  /// Kullanıldıktan sonra kaç kendi sırası beklenir.
  final int cooldown;
  final TozTarget target;
  final List<TozEffect> effects;
}

/// Boss yeteneğinin türü (Erlik, Murat 20 Ara).
enum BossSkillKind {
  /// Canı en yüksek düşmanı zincirler: kenara çekilemez, savunması düşer.
  /// Değerler: [savunma düşüşü], [BossSkill.ticks] düşmanın sırası.
  chain,

  /// Bütün düşman sahasına alan vuruşu + yanık. Değerler: [vuruş çarpanı,
  /// sıra başı yanık oranı], yanık [BossSkill.ticks] sıra.
  cauldron,

  /// Düşman sahasındaki her kahraman rastgele bir dostuna birer kez vurur
  /// (Kargaşa'nın gölgesi).
  chaosShadow,

  /// Canı eşiğin altındaki düşmanlar düşer; boss her düşen için maks
  /// canının bir oranını öder. Değerler: [eşik, düşen başı bedel].
  deathCall,
}

/// Boss'un kendiliğinden kullandığı yetenek. Kut harcamaz; ya sabit bir
/// ritimle ([every] boss sırasında bir) ya da canı ilk kez [hpBelow]
/// altına inince bir kez gelir.
class BossSkill {
  const BossSkill({
    required this.id,
    required this.kind,
    this.every = 0,
    this.hpBelow = 0,
    this.warn = false,
    this.ticks = 0,
    this.values = const [],
  });

  final String id;
  final BossSkillKind kind;

  /// Ritim (0 = ritimsiz, eşikle gelir).
  final int every;

  /// Can eşiği (0 = eşiksiz).
  final double hpBelow;

  /// Bir sıra önceden haber verilir mi (rakip ekranında uyarı).
  final bool warn;
  final int ticks;
  final List<double> values;
}

/// Boss kuralları (Murat 20 Ara, Erlik): rakip tarafını tek başına kaplar,
/// sırada tek hedefe tek saldırı yapar, yetenekleri Kut'suz ve ritimlidir.
class BossDef {
  const BossDef({
    required this.skills,
    this.controlTrim = 1,
    this.dotScale = 0.2,
  });

  final List<BossSkill> skills;

  /// Saldırıyı engelleyen denetim etkileri boss'ta bu kadar sıra kısa sürer.
  final int controlTrim;

  /// Maks cana oranla işleyen zehir/yanık/can sökme boss'a bu oranda işler.
  final double dotScale;
}

class HeroDef {
  const HeroDef({
    required this.id,
    required this.team,
    required this.element,
    required this.role,
    required this.baseStats,
    this.passive,
    this.toz1,
    this.toz2,
    this.boss,
  });

  /// Boss ise kuralları; kahramanlarda null.
  final BossDef? boss;

  bool get isBoss => boss != null;

  final String id;
  final Team team;
  final HeroElement element;
  final Role role;

  /// 1. kademe, seviye 1 statları.
  final Stats baseStats;

  /// 1. kademede açılır, her kademede güçlenir.
  final PassiveDef? passive;

  /// 2. kademede açılır.
  final TozDef? toz1;

  /// 3. kademede açılır.
  final TozDef? toz2;
}
