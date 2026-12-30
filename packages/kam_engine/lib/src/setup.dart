/// Savaş kurulumu ve senaryolu olaylar.
library;

import 'miracles.dart';
import 'model.dart';
import 'state.dart';

class UnitSetup {
  const UnitSetup({
    required this.def,
    this.ownedTier = 1,
    this.startTier = 1,
    this.bonusStars = 0,
    this.baseStats,
    this.hpRatio = 1.0,
    this.disobeyChance = 0,
    this.gear = TozGear.none,
    this.id,
  });

  /// Takılı Töz'lerin savaş etkileri.
  final TozGear gear;

  final HeroDef def;

  /// Sahip olunan en yüksek kademe. Kahraman savaşa 1. kademeyle girer.
  final int ownedTier;

  /// Savaşa giriş kademesi (hikaye düşmanları için, ör. Ö2'de Şahmeran 3.
  /// kademeyle girer); [ownedTier]'ı aşamaz. Oyuncu kahramanları 1'dir.
  final int startTier;

  /// Sahip olunan kademenin üstünde doldurulmuş yıldızlar (0-5); yalnız
  /// sahip olunan kademede stat verir.
  final int bonusStars;

  /// Seviye ve ekipman dahil 1. kademe statları. Verilmezse şablonunki.
  final Stats? baseStats;

  /// Savaşa giriş canı, en yüksek cana oranla (savaşlar arası taşınan can).
  final double hpRatio;

  /// Saldırı emrini dinlememe olasılığı (kamla uyumu düşük kahraman).
  /// Paylaşılan tohumdan çekilir; iki cihazda aynı çıkar.
  final double disobeyChance;

  /// Verilmezse taraf ve sıraya göre üretilir (a0, a1, ...).
  final String? id;
}

class SideSetup {
  const SideSetup({
    required this.field,
    this.bench = const [],
    this.miracles = const {},
    this.critRing = false,
  });

  /// Oyuncunun uygulaması kritik halkasını biliyor mu; yalnız insan rakipli
  /// savaşta bakılır ([BattleSetup.critRing]).
  final bool critRing;

  /// En fazla 3.
  final List<UnitSetup> field;

  /// En fazla 2.
  final List<UnitSetup> bench;

  /// Bu savaşta kullanılabilecek mucizeler: hikayede açılmış ve şarjı dolu
  /// olanlar; dostluk ve turnuvada açılmış olanların hepsi.
  final Set<MiracleId> miracles;
}

class BattleSetup {
  const BattleSetup({
    required this.mode,
    required this.seed,
    required this.firstSide,
    required this.a,
    required this.b,
    this.scenario = const [],
    this.gentleman,
    this.miracleRoundLock = true,
    this.kutBonuses = true,
    this.toreExempt,
    this.tactics = false,
    this.heavySide,
  });

  /// Kritikte zamanlama halkası açık mı. İnsan rakipte iki uygulama da
  /// halkayı bilmeli: eski paket çarpanı okumaz, savaş iki cihazda ayrışırdı.
  bool get critRing => !mode.hasHumanOpponent || (a.critRing && b.critRing);

  final BattleMode mode;
  final int seed;
  final Side firstSide;

  /// PvP centilmenliği: başlarken "Sırayı rakibe ver" butonuna ilk basan
  /// taraf. Rakip başlar; bu tarafın kritik şansı savaş boyu gizlice artar
  /// (Rules.gentlemanCritChance). Varsa [firstSide]'ın rakibi olmalıdır.
  final Side? gentleman;
  final SideSetup a;
  final SideSetup b;
  final List<ScenarioEvent> scenario;

  /// Mucizeler [MiracleDef.unlockAfterRound] turundan önce kilitli mi?
  /// Yalnız testler ve deneme aracı kapatır.
  final bool miracleRoundLock;

  /// Biriktirme ödülleri açık mı: Kut faizi (Rules.kutInterestThreshold) ve
  /// elde tutulan Kut'un gücü (Rules.kutPowerPerKut). Yalnız testler kapatır.
  final bool kutBonuses;

  /// Güçlü vuruş ve Siper kullanılabilir mi (hikaye savaşları, Murat 24 Ara).
  final bool tactics;

  /// Ağır darbe hazırlayan taraf; null ise ağır darbe yok.
  final Side? heavySide;

  /// Töre muafiyeti (Murat 18 Ara): bu taraf aynı rakibin çekilmesine son
  /// [Rules.toreExemptWindow] içinde izin verdiyse (merhamet gösterdiyse),
  /// bu savaşta rakip yine çekilmek isteyince izin vermeyip saldırabilir ve
  /// töre cezası zarı atılmaz. Yalnız merhamet gösteren taraf muaftır; roller
  /// tersine dönerse ceza normal işler. Motor geçmişi bilmez: eşleşmede
  /// sunucu son bağışlamanın zamanına bakıp doldurur.
  final Side? toreExempt;
}

/// Hikaye savaşına yazılan sürpriz: koşul gerçekleşince sonuçlar bir kez
/// uygulanır.
class ScenarioEvent {
  const ScenarioEvent({
    required this.id,
    required this.when,
    required this.then,
  });

  final String id;
  final ScenarioCondition when;
  final List<ScenarioOutcome> then;
}

sealed class ScenarioCondition {
  const ScenarioCondition();
}

/// Tur [round]'a gelindi.
class RoundReached extends ScenarioCondition {
  const RoundReached(this.round);

  final int round;
}

/// Kahramanın canı [ratio] oranının altına düştü.
class UnitHpBelow extends ScenarioCondition {
  const UnitHpBelow(this.unitId, this.ratio);

  final String unitId;
  final double ratio;
}

/// Kahraman öldü.
class UnitIsDead extends ScenarioCondition {
  const UnitIsDead(this.unitId);

  final String unitId;
}

/// Kahraman küllerinden doğmuş (Semruk; sonradan yeniden düşse de sayılır).
class UnitReborn extends ScenarioCondition {
  const UnitReborn(this.unitId);

  final String unitId;
}

/// [side] tarafında en az [count] kahraman öldü.
class SideDeaths extends ScenarioCondition {
  const SideDeaths(this.side, this.count);

  final Side side;
  final int count;
}

/// Koşullardan biri gerçekleşti (hangisi önce gelirse).
class AnyOf extends ScenarioCondition {
  const AnyOf(this.conditions);

  final List<ScenarioCondition> conditions;
}

/// Koşulların hepsi gerçekleşti.
class AllOf extends ScenarioCondition {
  const AllOf(this.conditions);

  final List<ScenarioCondition> conditions;
}

/// [side] tarafında canı [ratio] oranının altına düşmüş canlı bir kahraman
/// var (hangisi olduğu fark etmez).
class SideUnitHpBelow extends ScenarioCondition {
  const SideUnitHpBelow(this.side, this.ratio);

  final Side side;
  final double ratio;
}

sealed class ScenarioOutcome {
  const ScenarioOutcome();
}

/// Savaşın ortasında kahraman iner. [slot] boşsa oraya, değilse ilk boş
/// yuvaya, o da yoksa yedeğe.
class SpawnUnit extends ScenarioOutcome {
  const SpawnUnit(this.side, this.unit, {this.slot, this.force = false});

  final Side side;
  final UnitSetup unit;
  final int? slot;

  /// Boş yuva yoksa canı (oranca) en düşük sahadaki kahraman yedeğe geçer,
  /// inen kahraman onun yerine sahaya çıkar (Merküt'ün inişi).
  final bool force;
}

/// Savaşı bitirir. [winner] null ise berabere.
class EndBattle extends ScenarioOutcome {
  const EndBattle({this.winner});

  final Side? winner;
}

/// Arayüzün göstereceği diyalog anahtarı.
class ShowDialogue extends ScenarioOutcome {
  const ShowDialogue(this.key);

  final String key;
}

/// Kahraman maks canının [percent] oranını kaybeder (savunma yok sayılır;
/// Mergen'in oku). [cause] arayüzde gösterilir.
class StrikeUnit extends ScenarioOutcome {
  const StrikeUnit(this.unitId, this.percent, {this.cause = 'senaryo'});

  final String unitId;
  final double percent;
  final String cause;
}

/// Kahramana senaryo etkisi: boss'ta da kısaltılmaz. [ticks], kahramanın
/// kendi tarafının sırası bittikçe azalır.
class AddStatus extends ScenarioOutcome {
  const AddStatus(
    this.unitId,
    this.kind,
    this.value,
    this.ticks, {
    this.source = 'senaryo',
  });

  final String unitId;
  final StatusKind kind;
  final double value;
  final int ticks;
  final String source;
}

/// [side] tarafının ölmüş kahramanları maks canlarının [hpRatio] oranıyla
/// kalkar: yuvası boşsa yerinde, doluysa yedekte.
class ReviveFallen extends ScenarioOutcome {
  const ReviveFallen(this.side, this.hpRatio);

  final Side side;
  final double hpRatio;
}

/// [side] tarafının sahadaki kahramanlarına etki (ör. 3 sıra saldırı
/// artışı). [ticks] o tarafın sırası bittikçe azalır.
class BuffSide extends ScenarioOutcome {
  const BuffSide(
    this.side,
    this.kind,
    this.value,
    this.ticks, {
    this.source = 'senaryo',
  });

  final Side side;
  final StatusKind kind;
  final double value;
  final int ticks;
  final String source;
}
