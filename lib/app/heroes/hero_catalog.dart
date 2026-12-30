/// Kahramanlar ekranının veri katmanı: 18 kahramanın adı, takımı, elementi,
/// rolü, kademe görselleri ve yetenek metinleri.
///
/// Şablonlar şimdilik motor test uygulamasındaki listeden gelir
/// (lib/sandbox/heroes.dart). Bozkurt dışındaki rol/stat/Töz'ler GEÇİCİ:
/// kahramanlar tasarlandıkça motorun Roster'ına taşınır ve buraya ad, kademe
/// adı, görsel eklenir.
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../../sandbox/heroes.dart';
import '../../sandbox/texts.dart' as sandbox;
import '../l10n/gen/app_localizations.dart';
import '../ui_assets.dart';
import 'hero_bond.dart';
import 'hero_progress.dart';
import 'hero_xp.dart';
import 'kam_level.dart';
import '../l10n/tx.dart';

/// Ekranlarda gösterilen kahraman.
class HeroEntry {
  const HeroEntry(this.source);

  final SandboxHero source;

  HeroDef get def => currentDef(source.def.id);
  String get id => source.def.id;
  Team get team => def.team;
  HeroElement get element => def.element;
  Role get role => def.role;

  /// Rol/stat/Töz'ü henüz tasarlanmadı mı?
  bool get draft => source.placeholder;

  String name(L l) => switch (id) {
    'bozkurt' => l.heroBozkurt,
    'tepegoz' => l.heroTepegoz,
    'dagHani' => l.heroDagHani,
    'sahmeran' => l.heroSahmeran,
    'arcura' => l.heroArcura,
    'bayanay' => l.heroBayanay,
    'merkut' => l.heroMerkut,
    'tulpar' => l.heroTulpar,
    'huma' => l.heroHuma,
    'abra' => l.heroAbra,
    'talayHan' => l.heroTalayHan,
    'yutpa' => l.heroYutpa,
    'yelbegen' => l.heroYelbegen,
    'semruk' => l.heroSemruk,
    'yalcuk' => l.heroYalcuk,
    'alKarisi' => l.heroAlKarisi,
    'itbarak' => l.heroItbarak,
    'kambar' => l.heroKambar,
    _ => source.name,
  };

  /// Kademe adları (1-3). Tasarlanmamış kahramanda yok.
  List<String>? get tierNames =>
      appIsTurkish ? _tierNamesTr[id] : _tierNamesEn[id];

  static const _tierNamesTr = {
    'bozkurt': ['Börü', 'Bozkurt', 'Kök Börü'],
    'tepegoz': ['Peri Oğlu', 'Tepegöz', 'Demir Dev'],
    'dagHani': ['Dağ İyesi', 'Dağ Hanı', 'Ulu Dağ Han'],
    'sahmeran': ['Yılan Kız', 'Şahmeran', 'Ulu Şahmeran'],
    'arcura': ['Genç Arçura', 'Arçura', 'Ulu Arçura'],
    'bayanay': ['Genç Bayanay', 'Bayanay Hatun', 'Ulu Bayanay Ana'],
    'merkut': ['Ak Merküt', 'Merküt', 'Gök Merküt'],
    'tulpar': ['Tay Tulpar', 'Tulpar', 'Gök Tulpar'],
    'huma': ['Ak Hüma', 'Hüma', 'Ulu Hüma'],
    'abra': ['Göl Abrası', 'Abra', 'Ulu Abra'],
    'talayHan': ['Talay Oğlu', 'Talay Han', 'Ulu Talay Han'],
    'yutpa': ['Genç Yutpa', 'Yutpa', 'Gün Yutan Yutpa'],
    'yelbegen': ['Genç Yelbegen', 'Yelbegen', 'Yedi Başlı Yelbegen'],
    'semruk': ['Kül Semruk', 'Semruk', 'Ulu Semruk'],
    'yalcuk': ['Kara Ay', 'Yalçuk', 'Dolunay Yalçuk'],
    'alKarisi': ['Al Kız', 'Al Karısı', 'Ulu Albastı'],
    'itbarak': ['İt Oğlan', 'Itbarak', 'Barak Han'],
    'kambar': ['Kara Tay Kambar', 'Kambar', 'Kambar Ata'],
  };

  // Sıfatlar çevrilir, özel adlar kalır; orta kademe ARB'deki adla aynı.
  static const _tierNamesEn = {
    'bozkurt': ['Wolf', 'Grey Wolf', 'Sky Wolf'],
    'tepegoz': ['Son of the Peri', 'Tepegöz', 'Iron Giant'],
    'dagHani': ['Mountain Spirit', 'Mountain Khan', 'Great Mountain Khan'],
    'sahmeran': ['Serpent Girl', 'Shahmaran', 'Great Shahmaran'],
    'arcura': ['Young Archura', 'Archura', 'Great Archura'],
    'bayanay': ['Young Bayanay', 'Lady Bayanay', 'Great Mother Bayanay'],
    'merkut': ['White Merküt', 'Merküt', 'Sky Merküt'],
    'tulpar': ['Tulpar Foal', 'Tulpar', 'Sky Tulpar'],
    'huma': ['White Hüma', 'Hüma', 'Great Hüma'],
    'abra': ['Lake Abra', 'Abra', 'Great Abra'],
    'talayHan': ['Son of Talay', 'Talay Khan', 'Great Talay Khan'],
    'yutpa': ['Young Yutpa', 'Yutpa', 'Sun-Swallowing Yutpa'],
    'yelbegen': ['Young Yelbegen', 'Yelbegen', 'Seven-Headed Yelbegen'],
    'semruk': ['Ash Semruk', 'Semruk', 'Great Semruk'],
    'yalcuk': ['Dark Moon', 'Yalçuk', 'Full Moon Yalçuk'],
    'alKarisi': ['Al Girl', 'Al Karısı', 'Great Albastı'],
    'itbarak': ['Dog Boy', 'Itbarak', 'Barak Khan'],
    'kambar': ['Black Foal Kambar', 'Kambar', 'Father Kambar'],
  };

  /// Kademe görselinin paketteki yolu (beyaz zemini silinmiş, en uzun kenar
  /// 1200 px). Yeni görsel için yalnız dosyayı eklemek yeter.
  static String artPath(String id, int tier) =>
      'assets/ui/heroes/hero_${id}_$tier.webp';

  /// Kademenin görseli (yoksa en yakın alt kademeninki).
  String? art(int tier) {
    for (var t = tier; t >= 1; t--) {
      final p = artPath(id, t);
      if (UiAssets.instance.hasPath(p)) return p;
    }
    return null;
  }

  /// Kahraman kartında 1. kademe görselinin nereye yakınlaşacağı. Yoksa
  /// görselin tamamı gösterilir.
  CardFocus? get cardFocus => switch (id) {
    // Yan duran kurt: baş sağ üstte.
    'bozkurt' => const CardFocus(x: 0.84, y: 0.36, aspect: 1.258, height: 1.5),
    'tepegoz' => const CardFocus(x: 0.40, y: 0.08, aspect: 0.747),
    'dagHani' => const CardFocus(x: 0.44, y: 0.11, aspect: 0.56),
    'sahmeran' => const CardFocus(x: 0.38, y: 0.08, aspect: 0.644),
    'arcura' => const CardFocus(x: 0.38, y: 0.07, aspect: 0.594),
    'bayanay' => const CardFocus(x: 0.45, y: 0.10, aspect: 0.422),
    'merkut' => const CardFocus(x: 0.47, y: 0.15, aspect: 0.90, height: 2.0),
    'tulpar' => const CardFocus(x: 0.17, y: 0.13, aspect: 0.685),
    'huma' => const CardFocus(x: 0.30, y: 0.15, aspect: 0.749),
    'abra' => const CardFocus(x: 0.30, y: 0.15, aspect: 0.699),
    'talayHan' => const CardFocus(x: 0.53, y: 0.11, aspect: 0.515),
    'yutpa' => const CardFocus(x: 0.88, y: 0.42, aspect: 1.97, height: 1.2),
    'yelbegen' => const CardFocus(x: 0.62, y: 0.12, aspect: 0.727),
    'semruk' => const CardFocus(x: 0.68, y: 0.10, aspect: 0.777),
    'yalcuk' => const CardFocus(x: 0.50, y: 0.08, aspect: 0.371),
    'alKarisi' => const CardFocus(x: 0.47, y: 0.06, aspect: 0.598),
    'itbarak' => const CardFocus(x: 0.72, y: 0.10, aspect: 0.742),
    'kambar' => const CardFocus(x: 0.42, y: 0.08, aspect: 0.717),
    _ => null,
  };

  /// [tier] kademede, [level] seviyedeki statlar (seviye başına +%2);
  /// [bond] uyum çarpanı (70 üstü uyum +%10'a kadar).
  /// [bonusStars]: 3. kademeden sonraki ek yıldızlar.
  Stats stats(int tier, {int level = 1, double bond = 1, int bonusStars = 0}) =>
      def.baseStats
          .scaled(levelStatFactor(level) * bond)
          .scaled(Rules.tierStatFactor(tier, bonusStars: bonusStars));

  /// Kahraman başına savaş gücü. GEÇİCİ formül (karar: son statların
  /// ağırlıklı toplamı + açık Töz/pasif başına sabit puan); ekonomi
  /// dengelenince değişecek.
  int power(int tier, {int level = 1, double bond = 1, int bonusStars = 0}) {
    final s = stats(tier, level: level, bond: bond, bonusStars: bonusStars);
    final abilities =
        (def.passive != null ? 1 : 0) +
        (tier >= 2 ? 1 : 0) +
        (tier >= 3 ? 1 : 0);
    // Statlar ×100 ölçekte (Murat 18 Ara): 1. sv 1. kademe bir kahraman
    // ~45 bin, 50. sv 3. kademe ~125 bin; 5 kişilik takım ~600 bine çıkar.
    // Ekipman, tılsım ve araştırma eklenince milyonlara uzanır.
    return (s.hp / 10 + s.attack * 2 + s.defense * 300 + abilities * 5000)
        .round();
  }
}

final List<HeroEntry> heroCatalog = [
  for (final h in sandboxHeroes) HeroEntry(h),
];

/// Kam seviyesi başına hesap savaş gücüne eklenen puan.
const kamPowerPerLevel = 10000;

/// Ana sayfa ve profildeki savaş gücü (Murat 18 Ara): YALNIZ sahip olunan
/// kahramanların gücü (sahip kademe, seviye, uyum) + kam seviyesi katkısı.
/// Ekipman, tılsım ve araştırma gelince onlar da eklenecek.
int accountWarPower() {
  var total = KamProgress.instance.level * kamPowerPerLevel;
  for (final h in heroCatalog) {
    if (!HeroProgress.owns(h.id)) continue;
    total += h.power(
      HeroProgress.ownedTier(h.id),
      level: HeroProgress.level(h.id),
      bond: HeroBond.instance.statFactorOf(h.id),
      bonusStars: HeroProgress.bonusStars(h.id),
    );
  }
  return total;
}

String teamLabel(L l, Team t) => switch (t) {
  Team.yer => l.teamYer,
  Team.gok => l.teamGok,
  Team.yeralti => l.teamYeralti,
};

Color teamTint(Team t) => sandbox.teamColor(t);

/// Takım amblemi (Murat'ın Nano Banana görselleri).
UiAsset teamEmblemAsset(Team t) => switch (t) {
  Team.yer => UiAsset.teamEmblemYer,
  Team.gok => UiAsset.teamEmblemGok,
  Team.yeralti => UiAsset.teamEmblemYeralti,
};

/// Kilim element/rol ikonunun yolu (assets/ui/icon_el_*.webp,
/// icon_role_*.webp); pakette yoksa null.
String? elementIconPath(HeroElement e) {
  final p = 'assets/ui/icon_el_${e.name}.webp';
  return UiAssets.instance.hasPath(p) ? p : null;
}

String? roleIconPath(Role r) {
  final p = 'assets/ui/icon_role_${r.name}.webp';
  return UiAssets.instance.hasPath(p) ? p : null;
}

String elementLabel(L l, HeroElement e) => switch (e) {
  HeroElement.od => l.elementOd,
  HeroElement.sub => l.elementSub,
  HeroElement.toprak => l.elementToprak,
  HeroElement.agac => l.elementAgac,
  HeroElement.temur => l.elementTemur,
  HeroElement.yel => l.elementYel,
};

Color elementTint(HeroElement e) => sandbox.elementColor(e);

IconData elementIcon(HeroElement e) => switch (e) {
  HeroElement.od => Icons.local_fire_department,
  HeroElement.sub => Icons.water_drop,
  HeroElement.toprak => Icons.landscape,
  HeroElement.agac => Icons.park,
  HeroElement.temur => Icons.hardware,
  HeroElement.yel => Icons.air,
};

String roleLabel(L l, Role r) => switch (r) {
  Role.onder => l.roleOnder,
  Role.vurucu => l.roleVurucu,
  Role.kalkan => l.roleKalkan,
  Role.yardimci => l.roleYardimci,
};

IconData roleIcon(Role r) => switch (r) {
  Role.onder => Icons.workspace_premium,
  Role.vurucu => Icons.flash_on,
  Role.kalkan => Icons.shield,
  Role.yardimci => Icons.healing,
};

String tozLabel(L l, String id) => switch (id) {
  'uluma' => l.tozUluma,
  'boru_yuregi' => l.tozBoruYuregi,
  'harac' => l.tozHarac,
  'cig' => l.tozCig,
  'ilkSu' => l.tozIlkSu,
  'yolSasirtma' => l.tozYolSasirtma,
  'avIzi' => l.tozAvIzi,
  'kutTasiyan' => l.tozKutTasiyan,
  'karanliktaKanat' => l.tozKaranliktaKanat,
  'binicisiniKurtarir' => l.tozBinicisiniKurtarir,
  'kirkGun' => l.tozKirkGun,
  'girdap' => l.tozGirdap,
  'gelgit' => l.tozGelgit,
  'birLokma' => l.tozBirLokma,
  'yediAgiz' => l.tozYediAgiz,
  'alevKanat' => l.tozAlevKanat,
  'hilalBoynuz' => l.tozHilalBoynuz,
  'cigerCalma' => l.tozCigerCalma,
  'disGecirme' => l.tozDisGecirme,
  'suruSaldirisi' => l.tozSuruSaldirisi,
  'kuruk' => l.tozKuruk,
  'yilkiAkini' => l.tozYilkiAkini,
  'geceBinisi' => l.tozGeceBinisi,
  'ayIsigi' => l.tozAyIsigi,
  'yeraltindanTasima' => l.tozYeraltindanTasima,
  'yenidenBitenBas' => l.tozYenidenBitenBas,
  'gunTutulmasi' => l.tozGunTutulmasi,
  'kabaranDeniz' => l.tozKabaranDeniz,
  'dipAkintisi' => l.tozDipAkintisi,
  'basaKonanGolge' => l.tozBasaKonanGolge,
  'goktenDalis' => l.tozGoktenDalis,
  'sonOk' => l.tozSonOk,
  'gidiklama' => l.tozGidiklama,
  'ikinciSu' => l.tozIkinciSu,
  'daginSiginagi' => l.tozDaginSiginagi,
  'magaraAgzi' => l.tozMagaraAgzi,
  _ => sandbox.tozNameTr(id),
};

String passiveLabel(L l, String id) => switch (id) {
  'disineKanDegen' => l.passiveDisineKanDegen,
  'periYuzugu' => l.passivePeriYuzugu,
  'yolcuTasi' => l.passiveYolcuTasi,
  'otlarinDili' => l.passiveOtlarinDili,
  'agacBoyu' => l.passiveAgacBoyu,
  'avinPayi' => l.passiveAvinPayi,
  'goguHabercisi' => l.passiveGoguHabercisi,
  'gorunmezKanat' => l.passiveGorunmezKanat,
  'devletGolgesi' => l.passiveDevletGolgesi,
  'derinSu' => l.passiveDerinSu,
  'dalgaYatistiran' => l.passiveDalgaYatistiran,
  'doymayanAgiz' => l.passiveDoymayanAgiz,
  'kesilenBas' => l.passiveKesilenBas,
  'kullerindenDogus' => l.passiveKullerindenDogus,
  'dolunay' => l.passiveDolunay,
  'alBasmasi' => l.passiveAlBasmasi,
  'suru' => l.passiveSuru,
  'yilkiPiri' => l.passiveYilkiPiri,
  _ => id,
};

String _num(double v) {
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

int _pct(double v) => (v * 100).round();

/// Töz'ün etkileri, motor verisinden.
/// Yanık bırakan Töz ve boss yetenekleri. Motorda yanık da zehirle aynı
/// etkidir ([StatusKind.poison]: her sıra başı canın bir oranı); oyuncuya
/// ateş olarak gösterilir ve anlatılır, kural değişmez.
bool isBurn(StatusKind? kind, String? source) =>
    kind == StatusKind.poison &&
    const {'alevKanat', 'karaKazan'}.contains(source);

String tozDescription(L l, TozDef t) => [
  for (final e in t.effects)
    switch (e) {
      TozDamage d => [
        l.effDamage(_num(d.multiplier)),
        if (d.ignoreDefense) l.effIgnoreDefense,
      ].join(' '),
      TozTeamAttackBuff b => l.effTeamAttack(_pct(b.percent), b.sira),
      TozTeamHeal h => l.effTeamHeal(_pct(h.percent)),
      TozSelfHeal h => l.effSelfHeal(_pct(h.percent)),
      TozStealKut k => l.effStealKut(k.amount, _mult(l, k.fallbackMultiplier)),
      TozConfuse _ => l.effConfuse,
      TozRoot r => l.effRoot(r.sira),
      TozPullBack _ => l.effPullBack,
      TozHold h => l.effHold(h.sira),
      TozLasso x => l.effLasso(x.sira),
      TozAreaWeaken w => l.effAreaWeaken(w.sira, _pct(w.attackDown)),
      TozPackAttack p => l.effPackAttack(_mult(l, p.multiplier)),
      TozDrain d => l.effDrain(_pct(d.percent)),
      TozExhaust x => l.effExhaust(x.cooldownAdd, x.sira, _pct(x.attackDown)),
      TozArmorBreak a => l.effArmorBreak(a.sira, _pct(a.percent)),
      TozRegen r => l.effRegen(r.sira, _pct(r.percent)),
      TozCarry c => l.effCarry(_pct(c.heal), c.enemySira),
      TozCounter c => l.effCounter(c.enemySira, _mult(l, c.multiplier)),
      TozDevour d => l.effDevour(_mult(l, d.multiplier)),
      TozEclipse e => l.effEclipse(e.enemySira, _pct(e.missChance)),
      TozTransfuse x => l.effTransfuse(
        _pct(x.give),
        _num(x.ratio),
        _pct(x.minHp),
      ),
      TozTeamReflect r => l.effTeamReflect(r.enemySira, _pct(r.percent)),
      TozResetCooldowns _ => l.effResetCooldowns,
      TozTakeFlight f => l.effTakeFlight(f.enemySira, _pct(f.nextAttackBonus)),
      TozDeathWard w => l.effDeathWard(w.enemySira),
      TozCurse c => l.effCurse(c.enemySira, c.curseSira, _pct(c.attackDown)),
      TozSureCrit c => l.effSureCrit(c.hits),
      TozMark k => l.effMark(k.sira, _pct(k.bonus)),
      TozExecute x => l.effExecute(
        _mult(l, x.multiplier),
        _pct(x.threshold),
        _mult(l, x.lowMultiplier),
      ),
      TozMultiHit h => l.effMultiHit(h.hits, _mult(l, h.multiplier)),
      TozPoison p when isBurn(StatusKind.poison, t.id) => l.effBurn(
        p.sira,
        _pct(p.percent),
      ),
      TozPoison p => l.effPoison(p.sira, _pct(p.percent)),
      TozAllyHeal h => l.effAllyHeal(_pct(h.percent)),
      TozAllyGuard g => l.effAllyGuard(g.enemySira, _pct(g.reduction)),
      TozAreaDamage d => l.effAreaDamage(_mult(l, d.multiplier)),
      TozTeamGuard g => l.effTeamGuard(g.enemySira, _pct(g.reduction)),
      TozCoverAllies c => l.effCoverAllies(
        c.enemySira,
        _pct(c.share),
        _pct(c.defenseBonus),
      ),
      TozSelfGuard g => [
        l.effSelfGuard(g.enemySira, _pct(g.reduction), _pct(g.reflect)),
        if (g.taunt) l.effTaunt,
      ].join(' '),
    },
].join(' ');

/// Pasifin verilen kademedeki etkisi.
String passiveDescription(L l, PassiveDef p, int tier) {
  final v = p.valuesFor(tier);
  return switch (p.kind) {
    PassiveKind.extraAttackOnKill => [
      l.passiveExtraAttack,
      if (v[0] > 0) l.passiveExtraAttackBonus(_pct(v[0])),
      if (v[1] > 0) l.passiveExtraAttackChain,
    ].join(' '),
    PassiveKind.allyAttackAura => l.passiveAllyAura(_pct(v[0])),
    PassiveKind.firstHitReduction => l.passiveFirstHit(_pct(v[0])),
    PassiveKind.allyDefenseAura => l.passiveAllyDefense(_pct(v[0])),
    PassiveKind.healLowestAlly => l.passiveHealLowest(_pct(v[0])),
    PassiveKind.evade => l.passiveEvade(_pct(v[0])),
    PassiveKind.critAura => l.passiveCritAura(_pct(v[0])),
    PassiveKind.regenLost => l.passiveRegenLost(_pct(v[0])),
    PassiveKind.critDampen => l.passiveCritDampen(_pct(v[0])),
    PassiveKind.packHunt => l.passivePackHunt(_pct(v[0])),
    PassiveKind.guardLowest => l.passiveGuardLowest(_pct(v[0])),
    PassiveKind.healCut => l.passiveHealCut(_pct(v[0])),
    PassiveKind.fullMoonGuard => l.passiveFullMoon(Rules.moonCycle, _pct(v[0])),
    PassiveKind.rebirth => l.passiveRebirth(_pct(v[0])),
    PassiveKind.woundRage => l.passiveWoundRage(_pct(v[0])),
    PassiveKind.killStack => l.passiveKillStack(_pct(v[0]), Rules.killStackMax),
    PassiveKind.killReward => [
      l.passiveKillReward(v[0].round()),
      if (v[1] > 0) l.passiveKillRewardHeal(_pct(v[1])),
    ].join(' '),
    PassiveKind.soulHarvest => tx(
      'Düşman düşünce en yüksek canının %${_pct(v[0])}\'ini toplar, sonraki '
          'vuruşu %${_pct(v[1])} güçlenir.',
      'When an enemy falls, it gathers ${_pct(v[0])}% of its max health and '
          'its next blow is ${_pct(v[1])}% stronger.',
    ),
    PassiveKind.sizeShift => l.passiveSizeShift(
      _pct(Rules.sizeShiftThreshold),
      _pct(v[0]),
      _pct(v[1]),
    ),
  };
}

/// Kart görselinde yakınlaşılacak nokta: [x], [y] görselin içinde kesir
/// (0-1, baş), [aspect] görselin en/boy oranı, [height] görsel boyunun kart
/// boyuna oranı, [anchorY] noktanın kartta duracağı yükseklik (kesir).
class CardFocus {
  const CardFocus({
    required this.x,
    required this.y,
    required this.aspect,
    this.height = 2.4,
    this.anchorY,
  });

  final double x;
  final double y;
  final double aspect;
  final double height;
  final double? anchorY;

  /// Dört ayaklılar ortada, insansılar üstte durur.
  double get anchor => anchorY ?? (aspect > 1 ? 0.52 : 0.26);
}

/// Takımın erdemi ve kusuru (her kahramanda hep açık pasif etkiler).
/// Sayılar motorun kurallarından gelir.
({String virtue, String virtueDesc, String flaw, String flawDesc}) teamTraits(
  L l,
  Team t,
) {
  final lowHp = _pct(Rules.yeraltiLowHpThreshold);
  return switch (t) {
    Team.yer => (
      virtue: l.virtueTevazu,
      virtueDesc: l.virtueTevazuDesc(_pct(Rules.yerTevazuReduction)),
      flaw: l.flawAgirkanli,
      flawDesc: l.flawAgirkanliDesc,
    ),
    Team.gok => (
      virtue: l.virtueBilgelik,
      virtueDesc: l.virtueBilgelikDesc(Rules.gokBilgelikDiscount),
      flaw: l.flawKibir,
      flawDesc: l.flawKibirDesc(_pct(Rules.gokKibirDefensePenalty)),
    ),
    Team.yeralti => (
      virtue: l.virtueGozuKara,
      virtueDesc: l.virtueGozuKaraDesc(lowHp, _pct(Rules.yeraltiGozuKaraBonus)),
      flaw: l.flawOfkeKorlugu,
      flawDesc: l.flawOfkeKorluguDesc(lowHp, _pct(Rules.yeraltiOfkeChance)),
    ),
  };
}

String _mult(L l, double v) {
  final s = _num(v);
  return l.localeName.startsWith('tr') ? s.replaceAll('.', ',') : s;
}

/// Elementin üstünlüğü, zayıflığı ve beslenmesi.
({String strong, String weak, String fed}) elementTraits(L l, HeroElement e) {
  final beats = elementBeats[e]!;
  final beatenBy = elementBeats.entries.firstWhere((x) => x.value == e).key;
  final feeder = elementFeeds.entries.firstWhere((x) => x.value == e).key;
  return (
    strong: l.elementStrongVs(
      elementLabel(l, beats),
      _mult(l, Rules.elementStrong),
    ),
    weak: l.elementWeakVs(
      elementLabel(l, beatenBy),
      _mult(l, Rules.elementWeak),
    ),
    fed: l.elementFedBy(elementLabel(l, feeder), _pct(Rules.elementFeedBonus)),
  );
}

String elementCycleText(L l) =>
    l.elementCycle(_mult(l, Rules.elementStrong), _mult(l, Rules.elementWeak));

/// Ganimetten sonra gösterilecek kahraman notu: kendiliğinden açılanlar
/// ([opened]) ve [gained] içinden oyuncunun açmasını bekleyenler. Yoksa null.
String? heroUnlockNote(
  L l, {
  Set<String> opened = const {},
  Iterable<String> gained = const [],
}) {
  String names(bool Function(String id) test) => [
    for (final h in heroCatalog)
      if (test(h.id)) h.name(l),
  ].join(', ');
  final open = names(opened.contains);
  final ready = names((id) => gained.contains(id) && HeroProgress.canOpen(id));
  final notes = [
    if (open.isNotEmpty) l.marketHeroOpened(open),
    if (ready.isNotEmpty)
      tx(
        '$ready açılmaya hazır! Kahramanlar sekmesinden aç.',
        '$ready can be unlocked! Open the Heroes tab.',
      ),
  ];
  return notes.isEmpty ? null : notes.join('\n');
}
