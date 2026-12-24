/// Savaşın değişen hâli. Motor bu nesneleri yerinde değiştirir; geri sarma ve
/// karşılaştırma için [BattleState.copy] ve [BattleState.hash] kullanılır.
library;

import 'miracles.dart';
import 'model.dart';
import 'rng.dart';
import 'rules.dart';

enum Side {
  a,
  b;

  Side get other => this == Side.a ? Side.b : Side.a;
}

enum BattleMode {
  /// Ana hikaye: mucize şarjı işler, senaryolu olaylar olabilir.
  story,

  /// Yan hikaye: ana hikaye gibi.
  sideStory,

  /// PvP: şarj işler, sıra süresi vardır.
  pvp,

  /// Dostluk maçı: her mucize maçta bir kez, şarja dokunmaz.
  friendly,

  /// Turnuva: dostluk gibi.
  tournament,

  /// Hazırlık maçı: oyuncu, kişiliğini ve takımını kendi ayarladığı bota
  /// karşı sınırsız savaşır. Şarja dokunmaz (her mucize maçta bir kez);
  /// XP, uyum ve cana etki etmez (arayüz yazmaz).
  practice;

  bool get usesCharge => this == story || this == sideStory || this == pvp;

  /// Rakip insan mı: çekilme isteği rakibe sorulur.
  bool get hasHumanOpponent =>
      this == pvp || this == friendly || this == tournament;
}

enum StatusKind {
  /// Saldırıya yüzde ekler (olumlu).
  attackBuff,

  /// Alınan hasarı yüzde azaltır (Ak Örtü, olumlu).
  damageReduction,

  /// Saldıramaz, Töz kullanamaz, sahadan çekilemez (Kök Bağı).
  rooted,

  /// Düşmanlar saldırı ve Töz'le yalnız bu kahramanı hedefleyebilir
  /// (Börü Yüreği, olumlu).
  taunt,

  /// Vuran düşman verdiği hasarın [Status.value] oranında hasar alır
  /// (Börü Yüreği, olumlu).
  reflect,

  /// Dostlara gelen düşman vuruşlarının [Status.value] oranını bu kahraman
  /// üstlenir (Mağara Ağzı, olumlu).
  cover,

  /// Savunmaya yüzde ekler (Mağara Ağzı, olumlu).
  defenseBuff,

  /// Her kendi sırası başında maks canın [Status.value] oranı kadar hasar
  /// (İlk Su, olumsuz).
  poison,

  /// Sıradaki ilk saldırısı rastgele bir dosta gider (Yol Şaşırtma,
  /// olumsuz).
  confused,

  /// İşaretleyen taraf bu kahramana [Status.value] oranında fazla vurur
  /// (Av İzi, olumsuz).
  marked,

  /// Düşmanlar hedef alamaz (Karanlıkta Kanat, olumlu).
  untargetable,

  /// Sıradaki ilk saldırı [Status.value] oranında güçlü (olumlu).
  empowered,

  /// Ölümcül vuruşu bir kez 1 canla atlatır (Binicisini Kurtarır, olumlu).
  deathWard,

  /// Bu kahramanı vuran düşman lanetlenir (Kırk Gün, olumlu).
  curseAura,

  /// Saldırı [Status.value] oranında düşer (Kırk Gün laneti, olumsuz).
  cursed,

  /// Bu sıra kritik şansına [Status.value] eklenir (Devlet Gölgesi, olumlu).
  shadowed,

  /// Sonraki [Status.value] isabetli vuruşu kesin kritik (Başa Konan Gölge,
  /// olumlu).
  sureCrit,

  /// Saldırıları [Status.value] olasılıkla ıskalar (Gün Tutulması, olumsuz).
  blinded,

  /// Dostlara gelen saldırıya karşı vuruş yapar (Yedi Ağız, olumlu).
  counter,

  /// Savunma [Status.value] oranında düşer (Hilal Boynuz, olumsuz).
  defenseDown,

  /// Her kendi sırası başında maks canın [Status.value] oranı iyileşir
  /// (Ay Işığı, olumlu).
  regen,

  /// Kenara çekilemez, takas edilemez (Diş Geçirme, olumsuz).
  held,

  /// Saldırı ve Töz'le yalnız etkiyi veren kahramanı hedefleyebilir
  /// (Kuruk, olumsuz).
  lassoed,
}

class Status {
  Status({
    required this.kind,
    required this.value,
    required this.ticksLeft,
    required this.tickOn,
    required this.source,
    required this.sourceSide,
    this.lowHpValue,
    this.lowHpThreshold = 0,
    this.sourceUnitId,
  });

  final StatusKind kind;
  final double value;

  /// Canı [lowHpThreshold] altındaki kahramanda [value] yerine bu değer.
  final double? lowHpValue;
  final double lowHpThreshold;

  double valueFor(double hpRatio) =>
      lowHpValue != null && hpRatio < lowHpThreshold ? lowHpValue! : value;

  /// Hangi tarafın sırası bittiğinde bir azalır.
  int ticksLeft;
  final Side tickOn;

  /// Etkiyi doğuran Töz ya da mucizenin kimliği (arayüz "neden" göstermek
  /// için kullanır).
  final String source;
  final Side sourceSide;

  /// Etkiyi veren kahraman (Töz'ü kullanan); mucizede null. Savaş raporunun
  /// katkı puanı (destek, savunma) buna yazılır.
  final String? sourceUnitId;

  bool get isPositive => switch (kind) {
    StatusKind.rooted ||
    StatusKind.poison ||
    StatusKind.confused ||
    StatusKind.marked ||
    StatusKind.cursed ||
    StatusKind.blinded ||
    StatusKind.defenseDown ||
    StatusKind.held ||
    StatusKind.lassoed => false,
    _ => true,
  };

  /// Aynı etkinin değeri değişmiş kopyası (kalkan azalması, kritik hakkı).
  Status withValue(double v) => Status(
    kind: kind,
    value: v,
    ticksLeft: ticksLeft,
    tickOn: tickOn,
    source: source,
    sourceSide: sourceSide,
    lowHpValue: lowHpValue,
    lowHpThreshold: lowHpThreshold,
    sourceUnitId: sourceUnitId,
  );

  Status copy() => Status(
    kind: kind,
    value: value,
    ticksLeft: ticksLeft,
    tickOn: tickOn,
    source: source,
    sourceSide: sourceSide,
    lowHpValue: lowHpValue,
    lowHpThreshold: lowHpThreshold,
    sourceUnitId: sourceUnitId,
  )..trimmed = trimmed;

  /// Boss'ta denetim süresi kısaltıldı mı (bir kez kısaltılır).
  bool trimmed = false;

  String canonical() =>
      '${kind.index}:${_num(value)}:$ticksLeft:${tickOn.index}:$source:${sourceSide.index}:${_num(lowHpValue)}:${_num(lowHpThreshold)}:$sourceUnitId';

  /// Tam sayı değerli double telefonda "1.0", JS'e derlenen sunucuda "1"
  /// yazılır; özet iki yerde aynı çıksın diye ikisi de "1" yazar.
  static String _num(double? v) =>
      v != null && v.isFinite && v == v.truncateToDouble()
      ? '${v.toInt()}'
      : '$v';
}

/// Taraf düzeyindeki etkiler (bir tarafın tümünü etkiler).
enum SideEffectKind {
  /// Bu taraf Töz kullanamaz (Susturan Toprak).
  tozLock,

  /// Bu tarafın kullandığı ilk mucize boşa düşer (Toprak Mührü).
  sealed,
}

class SideEffect {
  SideEffect({
    required this.kind,
    required this.ticksLeft,
    required this.source,
  });

  final SideEffectKind kind;
  int ticksLeft;
  final String source;

  SideEffect copy() =>
      SideEffect(kind: kind, ticksLeft: ticksLeft, source: source);

  String canonical() => '${kind.index}:$ticksLeft:$source';
}

/// Hazırlanan ağır darbe: hedef yuvadır, takasla yerine geçen yer.
class HeavyBlow {
  HeavyBlow({
    required this.unitId,
    required this.slot,
    required this.hpAtStart,
    required this.need,
    this.broken = false,
  });

  final String unitId;
  final int slot;

  /// Hazırlanırken canı; bu sıra aldığı hasar buradan ölçülür.
  final int hpAtStart;

  /// Bozmak için gereken hasar.
  final int need;
  bool broken;

  int dealt(Unit u) => (hpAtStart - u.hp).clamp(0, need);

  HeavyBlow copy() => HeavyBlow(
    unitId: unitId,
    slot: slot,
    hpAtStart: hpAtStart,
    need: need,
    broken: broken,
  );

  String canonical() => '$unitId:$slot:$hpAtStart:$need:${broken ? 1 : 0}';
}

enum UnitLocation { field, bench, withdrawn, dead }

class Unit {
  Unit({
    required this.id,
    required this.def,
    required this.side,
    required this.ownedTier,
    this.bonusStars = 0,
    required this.tier,
    required this.baseStats,
    required this.hp,
    required this.location,
    this.slot,
    this.disobeyChance = 0,
    this.gear = TozGear.none,
  });

  final String id;
  final HeroDef def;

  /// Takılı Töz'ler (pasif değiştiriciler ve Töz 3).
  final TozGear gear;

  /// [index]. Töz (1, 2 kahramanın kendi; 3 takılı Töz). Yoksa null.
  TozDef? tozAt(int index) => switch (index) {
    1 => def.toz1,
    2 => def.toz2,
    3 => gear.manual,
    _ => null,
  };

  /// Töz kullanılabilir mi: kendi Töz'leri sahip olunan kademeyle açılır
  /// (Töz 1 → 2. kademe, Töz 2 → 3.), takılı Töz her zaman.
  bool tozUnlocked(int index) =>
      tozAt(index) != null && (index == 3 || ownedTier >= index + 1);
  final Side side;

  /// Oyuncunun sahip olduğu en yüksek kademe; savaşta en fazla buraya evrilir.
  final int ownedTier;

  /// 3. kademeden sonraki ek yıldızlar (0-5).
  final int bonusStars;

  int tier;

  /// Seviye ve ekipman dahil, 1. kademe statları.
  final Stats baseStats;

  /// Saldırı emrini dinlememe olasılığı (uyum düşükse).
  final double disobeyChance;

  int hp;
  UnitLocation location;
  int? slot;

  /// Kan Bedeli'nden gelen kalıcı saldırı artışı.
  int flatAttackBonus = 0;

  /// [flatAttackBonus]'un kimden geldiği (kurban kimliği → miktar); katkı
  /// puanı için.
  final Map<String, int> flatAttackBy = {};

  final List<Status> statuses = [];

  /// Töz bekleme süreleri: [toz1, toz2, takılı Töz].
  final List<int> tozCooldowns = [0, 0, 0];

  bool attackedThisSira = false;

  /// Dişine Kan Değen: öldürmeden gelen ek saldırı bekliyor.
  bool bonusAttackPending = false;

  /// Bu sıra kullanılan ek saldırı sayısı.
  int bonusAttacksThisSira = 0;

  /// Bu sırada sahaya sürüldüyse sıra numarası (Yer: Ağırkanlı).
  int? deployedOnSira;

  /// Kan Bedeli'nde kurban edildiyse savaştan 1 canla çıkar.
  bool sacrificed = false;

  /// Kenara çekildiği sıra (bir sırada en fazla bir kenara çekme).
  int? withdrawnOnSira;

  /// Çekilmeye izin vermeyen tarafın cezasıyla savaş dışı kaldı: kenardadır,
  /// bir daha sahaya sürülemez, savaştan o anki canıyla çıkar.
  bool banished = false;

  /// Peri Yüzüğü'nün en son işlediği sıra (her rakip sırasında bir kez).
  int? firstHitUsedSira;

  /// Derin Su: kendi sırası bittiğindeki can; sonraki kendi sırası başında
  /// aradaki kayıp ölçülür.
  int? hpAtSiraEnd;

  /// Doymayan Ağız: bu savaşta öldürmelerden biriken saldırı yığını.
  int killStacks = 0;

  /// Kesilen Baş: canın düştüğü %75/%50/%25 eşiklerinden kaçının işlendiği.
  int headsLost = 0;

  /// Küllerinden Doğuş: savaşta bir kez; ölünce sonraki kendi sırası başında
  /// doğmayı bekler.
  bool reborn = false;
  bool rebirthPending = false;

  /// Sürü: bu kahramanı [hitBySira] sırasında vuran düşmanlar.
  int? hitBySira;
  final List<String> hitBy = [];

  /// Kenarda dinlendiği kendi sıra sayısı; [Rules.restSiraToReturn] olunca
  /// yeniden sahaya sürülebilir.
  int restedSira = 0;

  /// Boss: kendi sıra sayacı (yetenek ritmi) ve kullanılmış eşik
  /// yetenekleri.
  int bossSira = 0;
  final Set<String> bossFired = {};

  /// Yedekten ya da dinlenmesini bitirmiş olarak kenardan sahaya sürülebilir.
  bool get deployable =>
      !banished &&
      (location == UnitLocation.bench ||
          (location == UnitLocation.withdrawn &&
              restedSira >= Rules.restSiraToReturn));

  Stats get stats => baseStats.scaled(
    Rules.tierStatFactor(tier, bonusStars: tier == ownedTier ? bonusStars : 0),
  );

  int get maxHp => stats.hp;

  bool get isAlive => location != UnitLocation.dead;

  bool get onField => location == UnitLocation.field;

  double get hpRatio => maxHp == 0 ? 0 : hp / maxHp;

  bool get isRooted => statuses.any((s) => s.kind == StatusKind.rooted);

  Status? statusOf(StatusKind kind) {
    for (final s in statuses) {
      if (s.kind == kind) return s;
    }
    return null;
  }

  Unit copy() {
    final u =
        Unit(
            id: id,
            def: def,
            side: side,
            ownedTier: ownedTier,
            bonusStars: bonusStars,
            tier: tier,
            baseStats: baseStats,
            hp: hp,
            location: location,
            slot: slot,
            disobeyChance: disobeyChance,
            gear: gear,
          )
          ..flatAttackBonus = flatAttackBonus
          ..flatAttackBy.addAll(flatAttackBy)
          ..attackedThisSira = attackedThisSira
          ..bonusAttackPending = bonusAttackPending
          ..bonusAttacksThisSira = bonusAttacksThisSira
          ..deployedOnSira = deployedOnSira
          ..sacrificed = sacrificed
          ..withdrawnOnSira = withdrawnOnSira
          ..restedSira = restedSira
          ..banished = banished
          ..firstHitUsedSira = firstHitUsedSira
          ..hpAtSiraEnd = hpAtSiraEnd
          ..killStacks = killStacks
          ..headsLost = headsLost
          ..reborn = reborn
          ..rebirthPending = rebirthPending
          ..hitBySira = hitBySira
          ..bossSira = bossSira;
    u.hitBy.addAll(hitBy);
    u.bossFired.addAll(bossFired);
    u.statuses.addAll(statuses.map((s) => s.copy()));
    for (var i = 0; i < tozCooldowns.length; i++) {
      u.tozCooldowns[i] = tozCooldowns[i];
    }
    return u;
  }

  String canonical() => [
    id,
    tier,
    hp,
    location.index,
    slot ?? -1,
    flatAttackBonus,
    attackedThisSira ? 1 : 0,
    deployedOnSira ?? -1,
    sacrificed ? 1 : 0,
    withdrawnOnSira ?? -1,
    restedSira,
    banished ? 1 : 0,
    firstHitUsedSira ?? -1,
    hpAtSiraEnd ?? -1,
    killStacks,
    headsLost,
    reborn ? 1 : 0,
    rebirthPending ? 1 : 0,
    hitBySira ?? -1,
    hitBy.join(','),
    tozCooldowns.join(','),
    statuses.map((s) => s.canonical()).join(';'),
    if (def.isBoss) '$bossSira:${(bossFired.toList()..sort()).join(',')}',
  ].join('|');
}

class SideState {
  SideState({required this.side, required this.units, required this.kut});

  final Side side;
  final List<Unit> units;
  int kut;

  /// Bu savaşta kullanılabilecek mucizeler.
  final Set<MiracleId> availableMiracles = {};

  /// Bu savaşta kullanılan mucizeler ve kullanıldıkları tur.
  final Map<MiracleId, int> usedMiracles = {};

  final List<SideEffect> effects = [];

  /// Kargaşa bedeli: kahraman pasifleri savaş sonuna dek söner.
  bool passivesSuppressed = false;

  int consecutiveTimeouts = 0;

  Iterable<Unit> get field => units.where((u) => u.onField);

  Iterable<Unit> get bench =>
      units.where((u) => u.location == UnitLocation.bench);

  /// Sahada düşmüşler: ölmüş ama yuvasına henüz kimse sürülmemiş kahramanlar.
  /// Saldıramaz, hedef olamaz; yalnız can oranına 0 canla girer.
  Iterable<Unit> get fallen => units.where(
    (u) =>
        u.location == UnitLocation.dead &&
        u.slot != null &&
        atSlot(u.slot!) == null,
  );

  /// Sahadakiler ve sahada düşmüşler: takımın kalan can oranı bunlarla
  /// hesaplanır.
  Iterable<Unit> get fieldWithFallen => units.where(
    (u) =>
        u.onField ||
        (u.location == UnitLocation.dead &&
            u.slot != null &&
            atSlot(u.slot!) == null),
  );

  /// Şu an sahaya sürülebilecekler: yedek + dinlenmesini bitirenler.
  Iterable<Unit> get deployable => units.where((u) => u.deployable);

  Unit? atSlot(int slot) {
    for (final u in units) {
      if (u.onField && u.slot == slot) return u;
    }
    return null;
  }

  bool hasEffect(SideEffectKind kind) => effects.any((e) => e.kind == kind);

  SideEffect? effectOf(SideEffectKind kind) {
    for (final e in effects) {
      if (e.kind == kind) return e;
    }
    return null;
  }

  SideState copy() {
    final s =
        SideState(
            side: side,
            units: units.map((u) => u.copy()).toList(),
            kut: kut,
          )
          ..passivesSuppressed = passivesSuppressed
          ..consecutiveTimeouts = consecutiveTimeouts;
    s.availableMiracles.addAll(availableMiracles);
    s.usedMiracles.addAll(usedMiracles);
    s.effects.addAll(effects.map((e) => e.copy()));
    return s;
  }

  String canonical() => [
    side.index,
    kut,
    passivesSuppressed ? 1 : 0,
    consecutiveTimeouts,
    (availableMiracles.map((m) => m.index).toList()..sort()).join(','),
    (usedMiracles.entries.map((e) => '${e.key.index}@${e.value}').toList()
          ..sort())
        .join(','),
    effects.map((e) => e.canonical()).join(';'),
    units.map((u) => u.canonical()).join('/'),
  ].join('#');
}

enum OutcomeReason {
  /// Rakibin sahasında canlı kahraman kalmadı.
  fieldCleared,

  /// Tur sınırı (Rules.maxRounds) doldu, can yüzdeleriyle karar verildi.
  roundLimit,

  /// Üst üste sıra kaçırıldı.
  timeout,

  /// Senaryo savaşı bitirdi.
  scenario,

  /// Bir taraf savaştan çekildi (hikayede doğrudan, PvP'de rakip izin verince).
  retreated,
}

class BattleOutcome {
  const BattleOutcome({required this.winner, required this.reason});

  /// Berabere ise null.
  final Side? winner;
  final OutcomeReason reason;

  bool get isDraw => winner == null;

  @override
  String toString() => 'BattleOutcome(winner: $winner, reason: $reason)';
}

class BattleState {
  BattleState({
    required this.mode,
    required this.sides,
    required this.firstSide,
    required this.rng,
  }) : current = firstSide;

  final BattleMode mode;
  final Map<Side, SideState> sides;
  final Side firstSide;
  final BattleRng rng;

  Side current;

  /// 1'den başlar; iki taraf da oynayınca bir artar.
  int round = 1;

  /// Savaş boyunca oynanan sıra sayısı (1'den başlar).
  int sira = 1;

  BattleOutcome? outcome;

  /// PvP: çekilmek isteyen taraf; rakibin cevabı bekleniyor.
  Side? pendingRetreat;

  /// Rakibin hazırladığı ağır darbe; yoksa null.
  HeavyBlow? heavy;

  /// Yazgı Bükümü için: her sıra başında tarafın kopyası. Anahtar: sıra no.
  final Map<int, SideState> snapshots = {};

  /// Tetiklenmiş senaryo olaylarının kimlikleri.
  final Set<String> firedScenarioEvents = {};

  SideState get active => sides[current]!;

  SideState get opponent => sides[current.other]!;

  SideState sideOf(Side s) => sides[s]!;

  bool get isOver => outcome != null;

  Unit? unitById(String id) {
    for (final s in sides.values) {
      for (final u in s.units) {
        if (u.id == id) return u;
      }
    }
    return null;
  }

  BattleState copy() {
    final st =
        BattleState(
            mode: mode,
            sides: {for (final e in sides.entries) e.key: e.value.copy()},
            firstSide: firstSide,
            rng: rng.copy(),
          )
          ..current = current
          ..round = round
          ..sira = sira
          ..outcome = outcome
          ..pendingRetreat = pendingRetreat
          ..heavy = heavy?.copy();
    st.snapshots.addAll({
      for (final e in snapshots.entries) e.key: e.value.copy(),
    });
    st.firedScenarioEvents.addAll(firedScenarioEvents);
    return st;
  }

  String canonical() => [
    mode.index,
    current.index,
    round,
    sira,
    rng.state,
    outcome == null
        ? '-'
        : '${outcome!.winner?.index ?? -1}:${outcome!.reason.index}',
    pendingRetreat?.index ?? -1,
    sides[Side.a]!.canonical(),
    sides[Side.b]!.canonical(),
    if (heavy != null) heavy!.canonical(),
  ].join('\n');

  /// PvP'de iki cihazın aynı hâlde olduğunu doğrulamak için kısa özet
  /// (FNV-1a, 32 bit).
  int get hash {
    var h = 0x811C9DC5;
    for (final c in canonical().codeUnits) {
      h ^= c;
      h = BattleRng.mul32(h, 0x01000193);
    }
    return h;
  }
}
