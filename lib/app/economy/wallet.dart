/// Oyuncunun akçesi, kristali ve altı element cevheri (Murat 19 Ara).
///
/// Veri sunucuda (player_state); burası yalnız okur. Harcama ve kazanç
/// sunucu eylemleriyle olur (yıldız, Töz, Pazar, savaş sonu, hikaye).
library;

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';

import '../server/game_server.dart';

class Wallet extends ChangeNotifier {
  Wallet._() {
    GameServer.instance.addListener(notifyListeners);
  }

  static final Wallet instance = Wallet._();

  int get akce => GameServer.instance.data.akce;
  int get crystals => GameServer.instance.data.crystals;
  int oreOf(HeroElement e) => GameServer.instance.data.oreOf(e);

  bool canAfford({int akce = 0, Map<HeroElement, int> ore = const {}}) =>
      GameServer.instance.data.canAfford(akce: akce, ore: ore);

  /// Veri açılışta sunucudan okunur; geriye uyum için.
  Future<void> load() async {}
}
