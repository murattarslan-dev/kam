import 'package:kam_core/kam_core.dart';
import 'package:test/test.dart';

void main() {
  ActionOutcome run(
    String action,
    Map<String, Object?> args, [
    Map<String, Object?> state = const {},
  ]) => handleAction(state: state, action: action, args: args, now: 0, seed: 1);

  test('hediye kodu: 10 parça sahip olunmayan kahramanı açar', () {
    final o = run('prize_grant', {
      'prize': {
        'heroes': {'tepegoz': 10},
        'crystals': 5,
      },
    });
    expect(o.error, isNull);
    expect(o.data.owns('tepegoz'), isTrue);
    expect(o.data.shardsOf('tepegoz'), 0);
    expect(o.data.crystals, 5);
    expect(o.result['opened'], ['tepegoz']);
    expect((o.result['prize'] as Map)['heroes'], {'tepegoz': 10});
  });

  test('hediye kodu: sahip olunan kahramanın parçası elde kalır', () {
    final o = run(
      'prize_grant',
      {
        'prize': {
          'heroes': {'tepegoz': 10},
        },
      },
      {
        'unlocked': ['tepegoz'],
        'shards': {'tepegoz': 3},
      },
    );
    expect(o.data.shardsOf('tepegoz'), 13);
    expect(o.result['opened'], isEmpty);
  });

  test('yanlış yazılmış ödül reddedilir', () {
    for (final prize in <Object?>[
      null,
      <String, Object?>{},
      {'kristal': 5},
      {'crystals': 0},
      {'crystals': '5'},
      {
        'heroes': {'tepegöz': 10},
      },
      {'sticker': 'yok'},
    ]) {
      expect(run('prize_grant', {'prize': prize}).error, 'bad_prize');
    }
  });

  test('bağlama ödülü yalnız bağlı hesaba ve bir kez', () {
    expect(run('link_reward', {}).error, 'not_linked');
    final o = run('link_reward', {'linked': true});
    expect(o.error, isNull);
    expect(o.data.crystals, linkPrize.crystals);
    final again = run('link_reward', {'linked': true}, o.data.toJson());
    expect(again.error, 'claimed');
    expect(again.data.crystals, linkPrize.crystals);
  });
}
