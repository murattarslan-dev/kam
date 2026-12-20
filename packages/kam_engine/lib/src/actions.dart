/// Oyuncunun yapabileceği hamleler ve motorun döndürdüğü olaylar.
library;

import 'miracles.dart';
import 'state.dart';

/// Bir hamle. PvP'de yalnızca hamleler gönderilir, iki cihaz da uygular.
sealed class BattleAction {
  const BattleAction(this.side);

  final Side side;
}

class Attack extends BattleAction {
  const Attack(super.side, {required this.attackerId, required this.targetId});

  final String attackerId;
  final String targetId;
}

class UseToz extends BattleAction {
  const UseToz(
    super.side, {
    required this.unitId,
    required this.index,
    this.targetId,
  });

  final String unitId;

  /// 1 ya da 2 (kahramanın kendi Töz'leri), 3 takılı Töz.
  final int index;
  final String? targetId;
}

class Evolve extends BattleAction {
  const Evolve(super.side, {required this.unitId});

  final String unitId;
}

/// Sahadaki kahramanı çekip yerine yedekten birini sürer. Çekilen kahraman bu
/// savaşta bir daha sahaya giremez. Sıra harcamaz.
class Swap extends BattleAction {
  const Swap(
    super.side, {
    required this.fieldUnitId,
    required this.benchUnitId,
  });

  final String fieldUnitId;
  final String benchUnitId;
}

/// Yedekteki kahramanı boş bir yuvaya sürer.
class Deploy extends BattleAction {
  const Deploy(super.side, {required this.benchUnitId, required this.slot});

  final String benchUnitId;
  final int slot;
}

/// Sahadaki kahramanı yerine kimseyi sürmeden çeker.
class Withdraw extends BattleAction {
  const Withdraw(super.side, {required this.unitId});

  final String unitId;
}

class CastMiracle extends BattleAction {
  const CastMiracle(super.side, {required this.miracle, this.targetId});

  final MiracleId miracle;
  final String? targetId;
}

/// Oyuncu sırasını bitirir.
class Pass extends BattleAction {
  const Pass(super.side);
}

/// Sıra süresi doldu (PvP). Dışarıdan, sıra saati tarafından gönderilir.
class SiraTimeout extends BattleAction {
  const SiraTimeout(super.side);
}

/// Savaştan çekilme isteği (arayüz önce "emin misin" sorar). Hikayede savaş
/// hemen kaybedilir; insan rakipli modlarda rakibe sorulur.
class Retreat extends BattleAction {
  const Retreat(super.side);
}

/// Rakibin çekilme isteğine cevap. [allow] false: töreye aykırı saldırı;
/// cevap veren ağır ceza alır (tek kahraman, %3 can).
class RetreatAnswer extends BattleAction {
  const RetreatAnswer(super.side, {required this.allow});

  final bool allow;
}

enum RejectionCode {
  battleOver,
  notYourTurn,
  unknownUnit,
  notOnField,
  notOnBench,
  slotOccupied,
  invalidSlot,
  alreadyActed,

  /// Yer kahramanı sahaya sürüldüğü sıra saldıramaz (Ağırkanlı).
  justDeployed,
  invalidTarget,

  /// Kenara çekilen kahraman henüz dinlenmesini bitirmedi.
  resting,

  /// Bu sırada zaten bir kahraman kenara çekildi.
  withdrawLimit,

  /// Rakibin çekilme isteği cevap bekliyor ya da cevaplanacak istek yok.
  retreatPending,
  noRetreatToAnswer,

  /// Rakipte saldırıları üstüne çeken bir kahraman var (Börü Yüreği).
  mustTargetTaunt,
  notEnoughKut,
  onCooldown,
  tozNotUnlocked,
  maxTier,
  miracleUnavailable,
  miracleAlreadyUsed,

  /// Mucizenin etki grubu henüz açılmadı (5/10/15. tur sonrası).
  miracleLocked,
  needsTwoEnemies,
  needsAnotherAlly,
  wouldEmptyField,

  /// Kullananın canı Töz için fazla düşük (Gelgit).
  hpTooLow,

  /// Rakibin bir etkisi engelliyor. Arayüz önce göstermez; oyuncu deneyince
  /// titreşimle reddeder, sonra [Rejection.source]'u gösterir.
  locked,
}

class Rejection {
  const Rejection(this.code, {this.source, this.sourceSide});

  final RejectionCode code;

  /// [RejectionCode.locked] için engelleyen Töz ya da mucizenin kimliği.
  final String? source;
  final Side? sourceSide;

  @override
  String toString() =>
      'Rejection($code${source == null ? '' : ', source: $source'})';
}

/// Arayüzün oynatacağı olaylar, oluş sırasıyla.
sealed class BattleEvent {
  const BattleEvent();
}

class SiraStarted extends BattleEvent {
  const SiraStarted(this.side, this.sira, this.round);

  final Side side;
  final int sira;
  final int round;
}

class DamageDealt extends BattleEvent {
  const DamageDealt({
    required this.sourceId,
    required this.targetId,
    required this.amount,
    required this.crit,
    required this.miss,
    this.redirected = false,
    this.cause,
  });

  final String sourceId;
  final String targetId;
  final int amount;
  final bool crit;
  final bool miss;

  /// Öfke körlüğüyle kendi dostuna vurdu.
  final bool redirected;

  /// Töz ya da mucize kimliği; düz saldırıda null.
  final String? cause;
}

class UnitDied extends BattleEvent {
  const UnitDied(this.unitId, {this.sacrificed = false});

  final String unitId;
  final bool sacrificed;
}

class UnitHealed extends BattleEvent {
  const UnitHealed(this.unitId, this.amount, {this.sourceId, this.cause});

  final String unitId;
  final int amount;

  /// İyileştiren kahraman (Töz'ü kullanan, Kan Bedeli'nde kurban); mucize ya
  /// da dinlenmede null.
  final String? sourceId;

  /// Töz ya da mucize kimliği; dinlenmede "rest".
  final String? cause;
}

class HpLost extends BattleEvent {
  const HpLost(this.unitId, this.amount, this.cause);

  final String unitId;
  final int amount;
  final String cause;
}

class KutChanged extends BattleEvent {
  const KutChanged(this.side, this.kut, this.delta);

  final Side side;
  final int kut;
  final int delta;
}

class UnitEvolved extends BattleEvent {
  const UnitEvolved(this.unitId, this.tier);

  final String unitId;
  final int tier;
}

class UnitDeployed extends BattleEvent {
  const UnitDeployed(this.unitId, this.slot);

  final String unitId;
  final int slot;
}

class UnitWithdrawn extends BattleEvent {
  const UnitWithdrawn(this.unitId);

  final String unitId;
}

class TozUsed extends BattleEvent {
  const TozUsed(this.unitId, this.tozId);

  final String unitId;
  final String tozId;
}

class MiracleCast extends BattleEvent {
  const MiracleCast(this.side, this.miracle, {this.sealedBy});

  final Side side;
  final MiracleId miracle;

  /// Toprak Mührü'ne çarptıysa mührün kaynağı; mucize boşa düştü.
  final String? sealedBy;

  bool get wasSealed => sealedBy != null;
}

class StatusApplied extends BattleEvent {
  const StatusApplied(this.unitId, this.kind, this.source);

  final String unitId;
  final StatusKind kind;
  final String source;
}

class SideEffectApplied extends BattleEvent {
  const SideEffectApplied(this.side, this.kind, this.source);

  final Side side;
  final SideEffectKind kind;
  final String source;
}

class BuffsWiped extends BattleEvent {
  const BuffsWiped(this.side);

  final Side side;
}

class SideRewound extends BattleEvent {
  const SideRewound(this.side, this.toSira);

  final Side side;
  final int toSira;
}

/// Savaş raporu için katkı: bir kahramanın başkasının vuruşuna kattığı ek
/// hasar (destek) ya da takımından önlediği/üstüne çektiği hasar (savunma).
/// Saldırı (verilen hasar) ve şifa zaten [DamageDealt] ve [UnitHealed]'dan
/// okunur.
enum ContributionKind { support, defense }

class ContributionEarned extends BattleEvent {
  const ContributionEarned(
    this.unitId,
    this.kind,
    this.amount, {
    required this.forUnitId,
    required this.cause,
  });

  /// Puanı alan kahraman.
  final String unitId;
  final ContributionKind kind;
  final int amount;

  /// Destekte güçlenen vurucu, savunmada korunan kahraman.
  final String forUnitId;

  /// Töz ya da mucize kimliği, "besleme", "aura", "kan", "taunt".
  final String cause;
}

/// Boss yeteneği bir sonraki boss sırasında gelecek: rakip önlem alsın.
class BossTelegraph extends BattleEvent {
  const BossTelegraph(this.unitId, this.skillId);

  final String unitId;
  final String skillId;
}

class ScenarioFired extends BattleEvent {
  const ScenarioFired(this.eventId, {this.dialogue});

  final String eventId;
  final String? dialogue;
}

class RetreatRequested extends BattleEvent {
  const RetreatRequested(this.side);

  final Side side;
}

/// Çekilmeye izin verilmedi; [side] cezalandı, yalnız [keptUnitId] kaldı.
/// Kahraman uyumu düşük olduğu için saldırı emrini dinlemedi; saldırı
/// hakkı harcandı.
class UnitDisobeyed extends BattleEvent {
  const UnitDisobeyed(this.unitId);

  final String unitId;
}

class RetreatDenied extends BattleEvent {
  const RetreatDenied(this.side, this.keptUnitId, {this.exempt = false});

  /// İzin vermeyen (saldırmayı seçen) taraf.
  final Side side;

  /// Ceza çıktıysa sahada kalan tek kahraman; töre bu sefer cezalandırmadıysa
  /// null (savaş olduğu gibi sürer).
  final String? keptUnitId;

  /// Bu taraf son 24 saatte aynı rakibi bağışladığı için töre cezası zarı
  /// hiç atılmadı (BattleSetup.toreExempt).
  final bool exempt;

  bool get punished => keptUnitId != null;
}

class BattleEnded extends BattleEvent {
  const BattleEnded(this.outcome);

  final BattleOutcome outcome;
}

class ActionResult {
  const ActionResult.accepted(this.events) : rejection = null;

  const ActionResult.rejected(Rejection this.rejection) : events = const [];

  final List<BattleEvent> events;
  final Rejection? rejection;

  bool get accepted => rejection == null;
}
