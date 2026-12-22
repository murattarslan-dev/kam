/// Kahraman şablonları. Töz'ler her kahramanın yan hikayesinden doğar;
/// hikayesi yazılmamış kahramanlarda Töz yoktur.
library;

import 'model.dart';

abstract final class Roster {
  /// Bozkurt (Yer, Od, Önder). Kademeler: Börü, Bozkurt, Kök Börü.
  /// Pasif ilk anıdan, Uluma ikinci anıdan, Börü Yüreği üçüncü anıdan doğar.
  static const bozkurt = HeroDef(
    id: 'bozkurt',
    team: Team.yer,
    element: HeroElement.od,
    role: Role.onder,
    baseStats: Stats(hp: 110000, attack: 10500, defense: 35),
    passive: PassiveDef(
      id: 'disineKanDegen',
      kind: PassiveKind.extraAttackOnKill,
      valuesByTier: [
        [0.0, 0],
        [0.20, 0],
        [0.20, 1],
      ],
    ),
    toz1: TozDef(
      id: 'uluma',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.none,
      effects: [
        TozTeamAttackBuff(percent: 0.20, sira: 2),
        TozSelfHeal(percent: 0.20),
      ],
    ),
    toz2: TozDef(
      id: 'boru_yuregi',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.none,
      effects: [
        TozSelfGuard(reduction: 0.5, reflect: 0.5, enemySira: 2, taunt: true),
      ],
    ),
  );

  /// Tepegöz (Yer, Temür, Kalkan). Kademeler: Peri Oğlu, Tepegöz, Demir Dev.
  /// Dede Korkut'tan: perinin yüzüğü (ok batmaz, kılıç kesmez; gözü
  /// tek zayıf yeri), Oğuz'dan aldığı haraç, Basat'ın kaçtığı mağara.
  static const tepegoz = HeroDef(
    id: 'tepegoz',
    team: Team.yer,
    element: HeroElement.temur,
    role: Role.kalkan,
    baseStats: Stats(hp: 145000, attack: 8500, defense: 38),
    passive: PassiveDef(
      id: 'periYuzugu',
      kind: PassiveKind.firstHitReduction,
      valuesByTier: [
        [0.40],
        [0.50],
        [0.60],
      ],
    ),
    toz1: TozDef(
      id: 'harac',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.enemy,
      effects: [TozStealKut(amount: 2, fallbackMultiplier: 1.5)],
    ),
    toz2: TozDef(
      id: 'magaraAgzi',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.none,
      effects: [TozCoverAllies(share: 0.5, defenseBonus: 0.5, enemySira: 2)],
    ),
  );

  /// Dağ Hanı (Yer, Toprak, Kalkan). Kademeler: Dağ İyesi, Dağ Hanı, Ulu
  /// Dağ Han. Altay-Sayan dağ iyesi inancından: geçitteki taş yığınına
  /// taş bırakan yolcu, saygısızlığa salınan çığ, dağın koruduğu av.
  static const dagHani = HeroDef(
    id: 'dagHani',
    team: Team.yer,
    element: HeroElement.toprak,
    role: Role.kalkan,
    baseStats: Stats(hp: 155000, attack: 7500, defense: 40),
    passive: PassiveDef(
      id: 'yolcuTasi',
      kind: PassiveKind.allyDefenseAura,
      valuesByTier: [
        [0.10],
        [0.15],
        [0.20],
      ],
    ),
    toz1: TozDef(
      id: 'cig',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.none,
      effects: [TozAreaDamage(multiplier: 0.6)],
    ),
    toz2: TozDef(
      id: 'daginSiginagi',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.none,
      effects: [
        TozTeamGuard(reduction: 0.3, enemySira: 2),
        TozSelfHeal(percent: 0.15),
      ],
    ),
  );

  /// Şahmeran (Yer, Sub, Yardımcı). Kademeler: Yılan Kız, Şahmeran, Ulu
  /// Şahmeran. Cemşab anlatısından: otların dili, zehirli ilk su, Lokman
  /// Hekim'i yaratan ikinci su.
  static const sahmeran = HeroDef(
    id: 'sahmeran',
    team: Team.yer,
    element: HeroElement.sub,
    role: Role.yardimci,
    baseStats: Stats(hp: 100000, attack: 9500, defense: 30),
    passive: PassiveDef(
      id: 'otlarinDili',
      kind: PassiveKind.healLowestAlly,
      valuesByTier: [
        [0.05],
        [0.07],
        [0.10],
      ],
    ),
    toz1: TozDef(
      id: 'ilkSu',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.enemy,
      effects: [TozPoison(percent: 0.06, sira: 3)],
    ),
    toz2: TozDef(
      id: 'ikinciSu',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.ally,
      effects: [
        TozAllyHeal(percent: 0.40),
        TozAllyGuard(reduction: 0.20, enemySira: 2),
      ],
    ),
  );

  /// Arçura (Yer, Ağaç, Vurucu). Kademeler: Genç Arçura, Arçura, Ulu
  /// Arçura. İdil boyu orman iyesi: ağaç boyu büyüyüp ot boyu küçülür,
  /// yolcuyu yolundan şaşırtır, yakaladığını gıdıklayarak öldürür.
  static const arcura = HeroDef(
    id: 'arcura',
    team: Team.yer,
    element: HeroElement.agac,
    role: Role.vurucu,
    baseStats: Stats(hp: 90000, attack: 14000, defense: 25),
    passive: PassiveDef(
      id: 'agacBoyu',
      kind: PassiveKind.sizeShift,
      valuesByTier: [
        [0.15, 0.15],
        [0.20, 0.20],
        [0.25, 0.25],
      ],
    ),
    toz1: TozDef(
      id: 'yolSasirtma',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.enemy,
      effects: [TozConfuse()],
    ),
    toz2: TozDef(
      id: 'gidiklama',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.enemy,
      effects: [TozMultiHit(hits: 3, multiplier: 0.7)],
    ),
  );

  /// Bayanay (Yer, Ağaç, Vurucu). Kademeler: Genç Bayanay, Bayanay Hatun,
  /// Ulu Bayanay Ana. Saha av iyesi: avın payı, iz sürme, son ok.
  static const bayanay = HeroDef(
    id: 'bayanay',
    team: Team.yer,
    element: HeroElement.agac,
    role: Role.vurucu,
    baseStats: Stats(hp: 95000, attack: 13500, defense: 27),
    passive: PassiveDef(
      id: 'avinPayi',
      kind: PassiveKind.killReward,
      valuesByTier: [
        [1, 0],
        [1, 0.10],
        [2, 0.10],
      ],
    ),
    toz1: TozDef(
      id: 'avIzi',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.enemy,
      effects: [TozMark(bonus: 0.25, sira: 2)],
    ),
    toz2: TozDef(
      id: 'sonOk',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.enemy,
      effects: [TozExecute(multiplier: 2, threshold: 0.3, lowMultiplier: 3)],
    ),
  );

  /// Merküt (Gök, Yel, Önder). Kademeler: Ak Merküt, Merküt, Gök Merküt.
  /// Kutsal kartal (Bürküt): göğün habercisi, kutu yeryüzüne taşıyan kuş.
  static const merkut = HeroDef(
    id: 'merkut',
    team: Team.gok,
    element: HeroElement.yel,
    role: Role.onder,
    baseStats: Stats(hp: 105000, attack: 10500, defense: 32),
    passive: PassiveDef(
      id: 'goguHabercisi',
      kind: PassiveKind.allyAttackAura,
      valuesByTier: [
        [0.10, 0.10],
        [0.15, 0.15],
        [0.20, 0.20],
      ],
    ),
    toz1: TozDef(
      id: 'kutTasiyan',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.ally,
      effects: [TozResetCooldowns()],
    ),
    toz2: TozDef(
      id: 'goktenDalis',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.enemy,
      effects: [TozDamage(multiplier: 1.8, ignoreDefense: true)],
    ),
  );

  /// Tulpar (Gök, Yel, Vurucu). Kademeler: Tay Tulpar, Tulpar, Gök Tulpar.
  /// Görünmez kanatlı kahraman atı: karanlıkta kanat açar, binicisini
  /// kurtarır.
  static const tulpar = HeroDef(
    id: 'tulpar',
    team: Team.gok,
    element: HeroElement.yel,
    role: Role.vurucu,
    baseStats: Stats(hp: 90000, attack: 14000, defense: 25),
    passive: PassiveDef(
      id: 'gorunmezKanat',
      kind: PassiveKind.evade,
      valuesByTier: [
        [0.15],
        [0.20],
        [0.25],
      ],
    ),
    toz1: TozDef(
      id: 'karanliktaKanat',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.none,
      effects: [TozTakeFlight(enemySira: 1, nextAttackBonus: 0.5)],
    ),
    toz2: TozDef(
      id: 'binicisiniKurtarir',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.ally,
      effects: [TozDeathWard(enemySira: 2)],
    ),
  );

  static const huma = HeroDef(
    id: 'huma',
    team: Team.gok,
    element: HeroElement.od,
    role: Role.yardimci,
    baseStats: Stats(hp: 100000, attack: 9500, defense: 30),
    passive: PassiveDef(
      id: 'devletGolgesi',
      kind: PassiveKind.critAura,
      valuesByTier: [
        [0.10],
        [0.15],
        [0.20],
      ],
    ),
    toz1: TozDef(
      id: 'kirkGun',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.none,
      effects: [TozCurse(attackDown: 0.25, enemySira: 2, curseSira: 3)],
    ),
    toz2: TozDef(
      id: 'basaKonanGolge',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.ally,
      effects: [TozSureCrit(hits: 2)],
    ),
  );

  static const abra = HeroDef(
    id: 'abra',
    team: Team.gok,
    element: HeroElement.sub,
    role: Role.kalkan,
    baseStats: Stats(hp: 140000, attack: 8000, defense: 40),
    passive: PassiveDef(
      id: 'derinSu',
      kind: PassiveKind.regenLost,
      valuesByTier: [
        [0.10],
        [0.15],
        [0.20],
      ],
    ),
    toz1: TozDef(
      id: 'girdap',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.enemy,
      effects: [TozRoot(sira: 1)],
    ),
    toz2: TozDef(
      id: 'dipAkintisi',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.enemyResting,
      effects: [TozPullBack()],
    ),
  );

  static const talayHan = HeroDef(
    id: 'talayHan',
    team: Team.gok,
    element: HeroElement.sub,
    role: Role.kalkan,
    baseStats: Stats(hp: 135000, attack: 8500, defense: 38),
    passive: PassiveDef(
      id: 'dalgaYatistiran',
      kind: PassiveKind.critDampen,
      valuesByTier: [
        [0.50],
        [0.75],
        [1.00],
      ],
    ),
    toz1: TozDef(
      id: 'gelgit',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.ally,
      effects: [TozTransfuse(give: 0.15, ratio: 1.5, minHp: 0.30)],
    ),
    toz2: TozDef(
      id: 'kabaranDeniz',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.none,
      effects: [TozTeamReflect(percent: 0.20, enemySira: 2)],
    ),
  );

  static const yutpa = HeroDef(
    id: 'yutpa',
    team: Team.gok,
    element: HeroElement.od,
    role: Role.vurucu,
    baseStats: Stats(hp: 92000, attack: 14500, defense: 22),
    passive: PassiveDef(
      id: 'doymayanAgiz',
      kind: PassiveKind.killStack,
      valuesByTier: [
        [0.05],
        [0.07],
        [0.10],
      ],
    ),
    toz1: TozDef(
      id: 'birLokma',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.enemy,
      effects: [TozDevour(multiplier: 1.2)],
    ),
    toz2: TozDef(
      id: 'gunTutulmasi',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.none,
      effects: [TozEclipse(missChance: 0.35, enemySira: 1)],
    ),
  );

  static const yelbegen = HeroDef(
    id: 'yelbegen',
    team: Team.yeralti,
    element: HeroElement.yel,
    role: Role.onder,
    baseStats: Stats(hp: 110000, attack: 10500, defense: 34),
    passive: PassiveDef(
      id: 'kesilenBas',
      kind: PassiveKind.woundRage,
      valuesByTier: [
        [0.05],
        [0.07],
        [0.10],
      ],
    ),
    toz1: TozDef(
      id: 'yediAgiz',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.none,
      effects: [TozCounter(multiplier: 0.4, enemySira: 1)],
    ),
    toz2: TozDef(
      id: 'yenidenBitenBas',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.none,
      effects: [
        TozSelfHeal(percent: 0.30),
        TozTeamAttackBuff(percent: 0.20, sira: 2),
      ],
    ),
  );

  static const semruk = HeroDef(
    id: 'semruk',
    team: Team.yeralti,
    element: HeroElement.od,
    role: Role.vurucu,
    baseStats: Stats(hp: 95000, attack: 14000, defense: 24),
    passive: PassiveDef(
      id: 'kullerindenDogus',
      kind: PassiveKind.rebirth,
      valuesByTier: [
        [0.20],
        [0.30],
        [0.40],
      ],
    ),
    toz1: TozDef(
      id: 'alevKanat',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.enemy,
      effects: [TozDamage(multiplier: 1.3), TozPoison(percent: 0.05, sira: 2)],
    ),
    toz2: TozDef(
      id: 'yeraltindanTasima',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.ally,
      effects: [TozCarry(heal: 0.25, enemySira: 1)],
    ),
  );

  static const yalcuk = HeroDef(
    id: 'yalcuk',
    team: Team.yeralti,
    element: HeroElement.toprak,
    role: Role.kalkan,
    baseStats: Stats(hp: 140000, attack: 8000, defense: 42),
    passive: PassiveDef(
      id: 'dolunay',
      kind: PassiveKind.fullMoonGuard,
      valuesByTier: [
        [0.10],
        [0.15],
        [0.20],
      ],
    ),
    toz1: TozDef(
      id: 'hilalBoynuz',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.enemy,
      effects: [
        TozDamage(multiplier: 1.0),
        TozArmorBreak(percent: 0.30, sira: 2),
      ],
    ),
    toz2: TozDef(
      id: 'ayIsigi',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.none,
      effects: [TozRegen(percent: 0.08, sira: 3)],
    ),
  );

  static const alKarisi = HeroDef(
    id: 'alKarisi',
    team: Team.yeralti,
    element: HeroElement.sub,
    role: Role.yardimci,
    baseStats: Stats(hp: 100000, attack: 9500, defense: 30),
    passive: PassiveDef(
      id: 'alBasmasi',
      kind: PassiveKind.healCut,
      valuesByTier: [
        [0.20],
        [0.30],
        [0.40],
      ],
    ),
    toz1: TozDef(
      id: 'cigerCalma',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.enemy,
      effects: [TozDrain(percent: 0.10)],
    ),
    toz2: TozDef(
      id: 'geceBinisi',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.enemy,
      effects: [TozExhaust(cooldownAdd: 2, attackDown: 0.25, sira: 2)],
    ),
  );

  static const itbarak = HeroDef(
    id: 'itbarak',
    team: Team.yeralti,
    element: HeroElement.temur,
    role: Role.vurucu,
    baseStats: Stats(hp: 100000, attack: 13000, defense: 28),
    passive: PassiveDef(
      id: 'suru',
      kind: PassiveKind.packHunt,
      valuesByTier: [
        [0.15],
        [0.20],
        [0.25],
      ],
    ),
    toz1: TozDef(
      id: 'disGecirme',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.enemy,
      effects: [TozDamage(multiplier: 1.0), TozHold(sira: 2)],
    ),
    toz2: TozDef(
      id: 'suruSaldirisi',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.enemy,
      effects: [TozPackAttack(multiplier: 0.5)],
    ),
  );

  static const kambar = HeroDef(
    id: 'kambar',
    team: Team.yeralti,
    element: HeroElement.agac,
    role: Role.kalkan,
    baseStats: Stats(hp: 145000, attack: 8000, defense: 40),
    passive: PassiveDef(
      id: 'yilkiPiri',
      kind: PassiveKind.guardLowest,
      valuesByTier: [
        [0.15],
        [0.20],
        [0.25],
      ],
    ),
    toz1: TozDef(
      id: 'kuruk',
      kutCost: 2,
      cooldown: 3,
      target: TozTarget.enemy,
      effects: [TozLasso(sira: 1)],
    ),
    toz2: TozDef(
      id: 'yilkiAkini',
      kutCost: 3,
      cooldown: 4,
      target: TozTarget.none,
      effects: [
        TozAreaDamage(multiplier: 0.5),
        TozAreaWeaken(attackDown: 0.20, sira: 1),
      ],
    ),
  );

  // ------------------------------------------------------------------
  // Boss'lar: dükkânda ve kadroda görünmez, [all]'a girmez.

  static const _erlikSkills = [
    BossSkill(
      id: 'karaZincir',
      kind: BossSkillKind.chain,
      every: 2,
      ticks: 2,
      values: [0.30],
    ),
    BossSkill(
      id: 'karaKazan',
      kind: BossSkillKind.cauldron,
      every: 3,
      warn: true,
      ticks: 2,
      values: [0.8, 0.04],
    ),
    BossSkill(
      id: 'kargasaGolgesi',
      kind: BossSkillKind.chaosShadow,
      hpBelow: 0.90,
    ),
  ];

  static const _erlikPassive = PassiveDef(
    id: 'burayaInen',
    kind: PassiveKind.soulHarvest,
    valuesByTier: [
      [0.05, 0.5],
    ],
  );

  /// Erlik Han, hikaye boss'u (S1 9. bölüm; Murat 20 Ara). Sırada tek
  /// hedefe tek vuruş (Demir Asa). Statlar hikaye savaşının denge
  /// benzetimiyle ayarlandı (kam_core/test/story_battles_test.dart); etkinlikte
  /// zorluğa göre katlanır. Hikayede canı %35'e inince çekilir, bu
  /// yüzden Ölüm Çağrısı yalnız etkinlik sürümünde.
  static const erlik = HeroDef(
    id: 'erlik',
    team: Team.yeralti,
    element: HeroElement.temur,
    role: Role.onder,
    baseStats: Stats(hp: 650000, attack: 22000, defense: 50),
    passive: _erlikPassive,
    boss: BossDef(skills: _erlikSkills),
  );

  /// Erlik Han, etkinlik boss'u: sonuna dek savaşır.
  static const erlikEtkinlik = HeroDef(
    id: 'erlik',
    team: Team.yeralti,
    element: HeroElement.temur,
    role: Role.onder,
    baseStats: Stats(hp: 650000, attack: 22000, defense: 50),
    passive: _erlikPassive,
    boss: BossDef(
      skills: [
        ..._erlikSkills,
        BossSkill(
          id: 'olumCagrisiErlik',
          kind: BossSkillKind.deathCall,
          hpBelow: 0.35,
          values: [0.25, 0.05],
        ),
      ],
    ),
  );

  /// Al Karısı, İkinci Sezon final boss'u (S2 9. bölüm; Murat 21 Ara):
  /// Birinci Sezon'da soluk ırmakta karşılaşılan albastının kendisi,
  /// Aybüke'nin bedeninde. Erlik gibi tarafın ortasında tek başına durur;
  /// sırada tek hedefe tek vuruş, Kut'suz ritimli yetenekler. Statlar
  /// hikaye savaşının denge benzetimiyle ayarlandı
  /// (kam_core/test/story_battles_test.dart).
  static const alKarisiBoss = HeroDef(
    id: 'alKarisi',
    team: Team.yeralti,
    element: HeroElement.sub,
    role: Role.yardimci,
    baseStats: Stats(hp: 420000, attack: 15000, defense: 40),
    passive: PassiveDef(
      id: 'alBasmasi',
      kind: PassiveKind.healCut,
      valuesByTier: [
        [0.40],
      ],
    ),
    boss: BossDef(
      skills: [
        BossSkill(
          id: 'buzGibiEl',
          kind: BossSkillKind.chain,
          every: 2,
          ticks: 2,
          values: [0.30],
        ),
        BossSkill(
          id: 'karabasan',
          kind: BossSkillKind.cauldron,
          every: 3,
          warn: true,
          ticks: 2,
          values: [0.6, 0.03],
        ),
      ],
    ),
  );

  /// Merküt, Uçmağ'ın boss'u (Üç Dünya, 22 Ara).
  static final merkutBoss = HeroDef(
    id: merkut.id,
    team: merkut.team,
    element: merkut.element,
    role: merkut.role,
    baseStats: const Stats(hp: 260000, attack: 10000, defense: 40),
    passive: merkut.passive,
    boss: const BossDef(
      skills: [
        BossSkill(
          id: 'gokPencesi',
          kind: BossSkillKind.chain,
          every: 2,
          ticks: 2,
          values: [0.30],
        ),
        BossSkill(
          id: 'gokGurlemesi',
          kind: BossSkillKind.cauldron,
          every: 3,
          warn: true,
          ticks: 2,
          values: [0.7, 0.03],
        ),
      ],
    ),
  );

  /// Tepegöz, Bozkır'ın boss'u (Üç Dünya, 22 Ara).
  static final tepegozBoss = HeroDef(
    id: tepegoz.id,
    team: tepegoz.team,
    element: tepegoz.element,
    role: tepegoz.role,
    baseStats: const Stats(hp: 260000, attack: 10000, defense: 40),
    passive: tepegoz.passive,
    boss: const BossDef(
      skills: [
        BossSkill(
          id: 'kayaPrangasi',
          kind: BossSkillKind.chain,
          every: 2,
          ticks: 2,
          values: [0.30],
        ),
        BossSkill(
          id: 'yerSarsintisi',
          kind: BossSkillKind.cauldron,
          every: 3,
          warn: true,
          ticks: 2,
          values: [0.7, 0.03],
        ),
      ],
    ),
  );

  static const all = [
    bozkurt,
    tepegoz,
    dagHani,
    sahmeran,
    arcura,
    bayanay,
    merkut,
    tulpar,
    huma,
    abra,
    talayHan,
    yutpa,
    yelbegen,
    semruk,
    yalcuk,
    alKarisi,
    itbarak,
    kambar,
  ];
}
