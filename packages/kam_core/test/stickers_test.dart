import 'package:kam_core/kam_core.dart';
import 'package:test/test.dart';

void main() {
  test('çıkartma gövdesi: yalnız katalogdaki kimlikler', () {
    expect(stickerOf(stickerBody('insan_3')), 'insan_3');
    expect(stickerOf(':stk:insan_9:'), isNull);
    expect(stickerOf(':stk:yok_1:'), isNull);
    expect(stickerOf('merhaba'), isNull);
    expect(stickerSetOf('tepegoz_2')?.id, 'tepegoz');
  });

  test('varsayılan set açık, kristal seti alınır ve kalıcı', () {
    final d = PlayerData()..crystals = 200;
    expect(d.ownsStickerSet('insan'), isTrue);
    expect(d.ownsStickerSet('tepegoz'), isFalse);
    d.buyStickerSet('tepegoz');
    expect(d.crystals, 200 - stickerSetPrice);
    final back = PlayerData.fromJson(d.toJson());
    expect(back.ownsStickerSet('tepegoz'), isTrue);
    expect(() => back.buyStickerSet('tepegoz'), throwsA(isA<GameRuleError>()));
    expect(() => back.buyStickerSet('sahmeran'), throwsA(isA<GameRuleError>()));
  });

  test('etkinlik seti satın alınamaz, ödülle verilir', () {
    final d = PlayerData()..crystals = 1000;
    expect(() => d.buyStickerSet('nevruz'), throwsA(isA<GameRuleError>()));
    expect(d.grantStickerSet('nevruz'), isTrue);
    expect(d.ownsStickerSet('nevruz'), isTrue);
  });

  test('turnuva ödüllerindeki set katalogda', () {
    for (final p in const TourRules().prizes.values) {
      expect(stickerSetById, contains(p.sticker));
    }
  });

  test('sticker_buy eylemi', () {
    final out = handleAction(
      state: (PlayerData()..crystals = 50).toJson(),
      action: 'sticker_buy',
      args: {'set': 'alkarisi'},
      now: 0,
      seed: 1,
    );
    expect(out.error, 'not_enough');
  });
}
