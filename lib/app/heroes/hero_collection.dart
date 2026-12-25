/// Oyuncunun sahip olduğu kahramanlar (Murat 18 Ara): oyuna kahramansız
/// başlanır. Kahraman 10 parçası birikince ve hikaye şartı dolunca (Murat
/// 24 Ara: ekibe katıldığı bölüm ya da yan hikayesinin 1. bölümü) oyuncu açar.
///
/// Kural ve veri sunucuda (packages/kam_core PlayerData.owns).
library;

import 'package:flutter/foundation.dart';

import '../server/game_server.dart';

class HeroCollection extends ChangeNotifier {
  HeroCollection._() {
    GameServer.instance.addListener(notifyListeners);
  }

  static final HeroCollection instance = HeroCollection._();

  bool owns(String id) => GameServer.instance.data.owns(id);

  Future<void> load() async {}
}
