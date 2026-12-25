/// Arkadaş daveti (Murat 24 Ara): davet ettiği arkadaşları oyuna başlayan
/// oyuncu basamak basamak ödül alır. Davet edilen de önsözü bitirince bir
/// kez yoldaş hediyesi alır. Hediye indirmeye, kod girmeye ya da hesap
/// bağlamaya değil oyundaki ilerlemeye verilir: App Store indirme/kayıt
/// ödülünü reddedebiliyor, bölüm bitirme ödülüne izin veriyor (3.2.2(x)).
///
/// Kimin sayıldığını Edge işlevi (supabase/functions/game/invites.ts)
/// belirler ve sayıyı `invite_claim` eylemine koyar; burada basamaklar,
/// ödüller ve "bir kez alınır" kuralı durur.
library;

import 'player.dart';
import 'story.dart';
import 'tournament.dart';

/// Davet edilenin sayılması için bitirmesi gereken bölüm (önsözün dördü).
/// Yoldaş hediyesinin şartı da budur; davetin sayılması için ayrıca hesabını bağlamış olması gerekir.
const inviteChaptersNeeded = prologueChapters;

/// Oyuncu başkasının davet kodunu hesabı açıldıktan sonra bu kadar gün
/// içinde girebilir.
const inviteWindowDays = 7;

/// Davet sayısı → ödül. Parçalar seçmelidir.
const inviteRewards = <int, TourPrize>{
  1: TourPrize(akce: 1000),
  3: TourPrize(akce: 3000),
  5: TourPrize(crystals: 50, shards: 5),
  10: TourPrize(crystals: 100, shards: 10),
  20: TourPrize(crystals: 100, shards: 10),
  30: TourPrize(crystals: 150, shards: 10),
  40: TourPrize(crystals: 150, shards: 10),
  50: TourPrize(crystals: 300, shards: 20),
  60: TourPrize(crystals: 200, shards: 10),
  70: TourPrize(crystals: 200, shards: 10),
  80: TourPrize(crystals: 250, shards: 10),
  90: TourPrize(crystals: 250, shards: 10),
  100: TourPrize(crystals: 500, shards: 30),
};

/// Davet edilenin hediyesi: istediği bir kahramanı açmaya yeter.
const inviteGift = TourPrize(akce: 1000, shards: 10);

/// [PlayerData.inviteClaimed] içinde yoldaş hediyesinin yeri.
const inviteGiftStep = 0;

extension InviteRewards on PlayerData {
  /// [step] basamağının ödülünü verir; [invited] sayılan davet.
  TourPrize claimInvite(int step, int invited) {
    final prize = inviteRewards[step];
    if (prize == null) throw const GameRuleError('bad_args');
    if (invited < step) throw const GameRuleError('not_reached');
    if (!inviteClaimed.add(step)) throw const GameRuleError('claimed');
    grantPrize(prize);
    return prize;
  }

  /// Yoldaş hediyesi; [hasInviter] oyuncu bir davet kodu girmiş mi.
  TourPrize claimInviteGift({required bool hasInviter}) {
    if (!hasInviter) throw const GameRuleError('no_inviter');
    if (storyDone < inviteChaptersNeeded) {
      throw const GameRuleError('not_reached');
    }
    if (!inviteClaimed.add(inviteGiftStep)) {
      throw const GameRuleError('claimed');
    }
    grantPrize(inviteGift);
    return inviteGift;
  }
}
