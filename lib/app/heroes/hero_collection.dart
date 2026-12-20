/// Oyuncunun sahip olduğu kahramanlar (Murat 18 Ara): oyuna kahramansız
/// başlanır. Kahraman yan hikayesi bitince ya da 10 parçası birikince
/// (Murat 19 Ara; yan hikaye 10 parçaya denk) kazanılır.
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
