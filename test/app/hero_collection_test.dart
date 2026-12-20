import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/heroes/hero_catalog.dart';
import 'package:kam/app/heroes/hero_progress.dart';
import 'package:kam/app/heroes/kam_level.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam_core/kam_core.dart' show PlayerData;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('yeni oyuncu kahramansız; güç yalnız sahip olunanları sayar', () async {
    await GameServer.instance.debugUseLocal();
    final kam = KamProgress.instance.level * kamPowerPerLevel;
    expect(heroCatalog.where((h) => HeroProgress.owns(h.id)), isEmpty);
    expect(accountWarPower(), kam);

    await GameServer.instance.debugUseLocal(
      state: {
        'granted': ['bozkurt'],
      },
    );
    final bozkurt = heroCatalog.firstWhere((h) => h.id == 'bozkurt');
    expect(HeroProgress.owns('bozkurt'), isTrue);
    expect(accountWarPower(), kam + bozkurt.power(1));
  });

  test('istemcinin gücü sunucunun hesapladığıyla aynı', () async {
    await GameServer.instance.debugUseLocal(
      state: {
        'granted': ['bozkurt', 'tepegoz', 'merkut'],
        'xp': {'bozkurt': 900000},
        'kamXp': 50000,
        'stars': {'bozkurt': 4},
      },
    );
    final d = GameServer.instance.data;
    expect(
      accountWarPower(),
      d.warPower(GameServer.instance.now()),
    );
    expect(PlayerData.kamPowerPerLevel, kamPowerPerLevel);
  });
}
