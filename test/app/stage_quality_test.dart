import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/stage_quality.dart';

void main() {
  final quality = StageQuality.instance;

  setUp(() async {
    quality.reset();
    await GameServer.instance.debugUseLocal();
  });

  test('varsayılan yüksektir, yavaş cihazda kademe kademe iner', () {
    expect(quality.level, QualityLevel.high);
    quality.lower();
    expect(quality.level, QualityLevel.medium);
    quality.lower();
    quality.lower();
    expect(quality.level, QualityLevel.low);
  });

  test(
    'oyuncunun seçimi kendiliğinden değişmez ve sunucudan geri gelir',
    () async {
      await quality.choose(QualityLevel.high);
      quality.lower();
      expect(quality.level, QualityLevel.high);

      await quality.choose(QualityLevel.low);
      quality.reset();
      quality.applyServerSettings();
      expect(quality.level, QualityLevel.low);
      expect(quality.chosen, isTrue);
    },
  );
}
