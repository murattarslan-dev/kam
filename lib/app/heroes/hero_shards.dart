/// Kahraman parçaları ve yıldızlar (Murat 19 Ara).
///
/// - Bütün kahramanların parçaları düşer; 10 parça biriken ve hikaye şartı
///   dolan kahramanı oyuncu kendisi açar (Murat 25 Ara; parçalar harcanır).
///   Önsöz'de katılan iki kahraman kendiliğinden açılır. Yan hikayenin her
///   bölümü 3 parça verir.
/// - Açık kahramanın sonraki parçaları yıldız doldurmaya gider: oyuncu
///   parça + akçe harcayıp yıldızı doldurur. Kademe yolları sırayla açılır
///   ([EconomyRules.tierNeededForStar]).
///
/// Veri ve kurallar sunucuda (packages/kam_core PlayerData); burası okur ve
/// eylemleri sunucuya iletir.
library;

import 'package:flutter/foundation.dart';
import 'package:kam_core/kam_core.dart' show StarBlock;

import '../server/game_server.dart';

export 'package:kam_core/kam_core.dart' show StarBlock;

class HeroShards extends ChangeNotifier {
  HeroShards._() {
    GameServer.instance.addListener(notifyListeners);
  }

  static final HeroShards instance = HeroShards._();

  static GameServer get _s => GameServer.instance;

  /// Elde duran (harcanmamış) parça.
  int shardsOf(String id) => _s.data.shardsOf(id);

  /// Dolu yıldız (0-15).
  int starsOf(String id) => _s.data.starsOf(id);

  /// Oyuncunun "Kademe atlat" ile çıktığı kademe (1-3).
  int promotedOf(String id) => _s.data.promotedOf(id);

  /// Parçayla açılmış mı.
  bool unlocked(String id) => _s.data.unlocked.contains(id);

  Future<void> load() async {}

  /// Sonraki yıldız neden doldurulamıyor (null: doldurulabilir).
  StarBlock? blockFor(String id) => _s.data.starBlock(id);

  /// Sonraki yıldızı parça + akçe harcayarak doldurur (sunucuda).
  Future<bool> fillStar(String id) async =>
      (await _s.call('fill_star', {'hero': id})).ok;

  /// Şartları dolan kahramanı açar (sunucu denetler).
  Future<bool> open(String id) async =>
      (await _s.call('hero_open', {'hero': id})).ok;

  /// Bir sonraki kademeye atlatır (sunucu koşulları denetler).
  Future<bool> promote(String id) async =>
      (await _s.call('promote', {'hero': id})).ok;
}
