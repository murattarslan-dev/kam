/// Sandıklar (Murat 19-20 Ara): Envanter'de durur, açılınca akçe, rastgele
/// kahraman parçası, seçmeli parça ve (değerli sandıkta) cevher verir.
/// İçerik kuralı ortak pakette (packages/kam_core chests.dart); sandığı
/// sunucu açar, burası okur ve eylemi iletir.
library;

import 'package:flutter/foundation.dart';
import 'package:kam_core/kam_core.dart';

import '../server/game_server.dart';

export 'package:kam_core/kam_core.dart'
    show ChestKind, ChestSpec, ChestReward, rollChest;

class Chests extends ChangeNotifier {
  Chests._() {
    GameServer.instance.addListener(notifyListeners);
  }

  static final Chests instance = Chests._();

  static GameServer get _s => GameServer.instance;

  int countOf(ChestKind k) => _s.data.chestsOf(k);
  int get total => _s.data.chestTotal;

  Future<void> load() async {}

  /// Bir sandık açar (sunucuda). Sandık yoksa ya da açılamazsa null.
  Future<ChestReward?> open(ChestKind k) async {
    if (countOf(k) <= 0) return null;
    final r = await _s.call('chest_open', {'kind': k.name});
    if (!r.ok) return null;
    return ChestReward.fromJson(r.result);
  }

  /// Bugün reklamla alınabilecek sandık.
  int get adLeft => _s.data.adChestLeft(_s.now());

  /// Reklam izlendi: günlük sandık Envanter'e girer.
  Future<bool> takeAdChest() async => (await _s.call('chest_ad')).ok;

  /// Bekleyen seçmeli parçaları seçilen kahramana verir; açılanları döner.
  Future<Set<String>> grantChoice(String heroId) async =>
      (await _s.call('chest_choice', {'hero': heroId})).opened;
}
