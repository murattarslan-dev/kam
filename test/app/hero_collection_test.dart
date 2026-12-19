import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/heroes/hero_catalog.dart';
import 'package:kam/app/heroes/hero_collection.dart';
import 'package:kam/app/heroes/hero_progress.dart';
import 'package:kam/app/heroes/kam_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HeroCollection.instance.debugReset();
  });

  test('yeni oyuncu kahramansız; güç yalnız sahip olunanları sayar', () async {
    await HeroProgress.loadAll();
    final kam = KamProgress.instance.level * kamPowerPerLevel;
    expect(heroCatalog.where((h) => HeroProgress.owns(h.id)), isEmpty);
    expect(accountWarPower(), kam);

    await HeroCollection.instance.grant('bozkurt');
    final bozkurt = heroCatalog.firstWhere((h) => h.id == 'bozkurt');
    expect(HeroProgress.owns('bozkurt'), isTrue);
    expect(accountWarPower(), kam + bozkurt.power(1));
  });

  test('eski test aracının "hepsini ver" bayrağı sahiplik vermez', () async {
    SharedPreferences.setMockInitialValues({'heroes_debug_all': true});
    await HeroProgress.loadAll();
    expect(heroCatalog.where((h) => HeroProgress.owns(h.id)), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('heroes_debug_all'), isFalse);
  });
}
