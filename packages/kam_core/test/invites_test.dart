import 'package:kam_core/kam_core.dart';
import 'package:test/test.dart';

void main() {
  ActionOutcome claim(PlayerData d, Object? step, Object? invited) =>
      handleAction(
        state: d.toJson(),
        action: 'invite_claim',
        args: {'step': step, 'invited': invited},
        now: 0,
        seed: 1,
      );

  test('basamağa ulaşınca ödül bir kez alınır', () {
    final first = claim(PlayerData(), 5, 5);
    expect(first.error, isNull);
    expect(first.data.crystals, 50);
    expect(first.data.chestChoice, 5);
    expect(PlayerData.fromJson(first.data.toJson()).inviteClaimed, {5});

    final again = claim(first.data, 5, 6);
    expect(again.error, 'claimed');
    expect(again.data.crystals, 50);
  });

  test('ulaşılmamış, olmayan ya da sayısı gelmeyen basamak verilmez', () {
    expect(claim(PlayerData(), 10, 9).error, 'not_reached');
    expect(claim(PlayerData(), 7, 50).error, 'bad_args');
    expect(claim(PlayerData(), 1, null).error, 'bad_args');
  });

  test('atlanan basamaklar sonradan alınabilir', () {
    final d = claim(PlayerData(), 3, 3).data;
    final e = claim(d, 1, 3);
    expect(e.error, isNull);
    expect(e.data.akce, 4000);
  });

  test('yoldaş hediyesi: kod girmiş ve önsözü bitirmiş oyuncuya bir kez', () {
    ActionOutcome gift(PlayerData d, {Object? inviter = true}) => handleAction(
      state: d.toJson(),
      action: 'invite_gift',
      args: {'hasInviter': inviter},
      now: 0,
      seed: 1,
    );
    PlayerData at(int done) => PlayerData()
      ..storyDone = done
      ..storyLooted = done;
    expect(gift(at(4), inviter: null).error, 'no_inviter');
    expect(gift(at(3)).error, 'not_reached');
    final ok = gift(at(4));
    expect(ok.error, isNull);
    expect(ok.data.chestChoice, 10);
    expect(gift(ok.data).error, 'claimed');
    // Hediye, davet basamaklarını etkilemez.
    expect(claim(ok.data, 1, 1).error, isNull);
  });

  test('10, 20 ... 100 basamaklarının hepsinde ödül var', () {
    for (var n = 10; n <= 100; n += 10) {
      expect(inviteRewards[n]!.crystals, greaterThan(0), reason: '$n');
    }
  });
}
