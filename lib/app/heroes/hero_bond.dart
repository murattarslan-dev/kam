/// Kahraman uyumu (kamla bağ), 0-100 (Murat 17 Ara; sıfırlamadan önceki
/// uyum kararlarından).
///
/// - Her kahraman 50 ile başlar.
/// - Sahada savaşınca +2, kazanınca +1 daha. Yedekte kalıp hiç girmeyen
///   kahramanın uyumu düşmez (Murat 17 Ara: savaşa gidip XP alıyor).
/// - Hiç savaşa götürülmediği her gün −1 (sürekli, saat saat işler).
/// - Mizaç: sadık yarı hızla düşer ve 30'un altına inmez; asi iki kat
///   hızla düşer ve sıfıra kadar iner; dengeli normal.
/// - Etki: 30'un altında saldırı emrini dinlemeyebilir (%5'ten başlar,
///   0'da %35; paylaşılan tohumla). 70'in üstünde temel statlara +%0'dan
///   100'de +%10'a kadar.
///
/// Kurallar ortak pakette (packages/kam_core), puanlar sunucuda; savaş
/// sonunda sunucu günceller.
library;

import 'package:flutter/foundation.dart';
import 'package:kam_core/kam_core.dart';

import '../server/game_server.dart';

export 'package:kam_core/kam_core.dart'
    show
        Temperament,
        BondRules,
        temperamentOf,
        applyBondDelta,
        disobeyChanceFor,
        bondStatFactor;

/// Kahramanların uyum puanları (sunucudaki verinin okuma yüzü).
class HeroBond extends ChangeNotifier {
  HeroBond._() {
    GameServer.instance.addListener(notifyListeners);
  }

  static final HeroBond instance = HeroBond._();

  static GameServer get _s => GameServer.instance;

  /// Şu anki uyum (götürülmediği günlerin kaybı işlenmiş).
  double scoreOf(String heroId) => _s.data.bondOf(heroId, _s.now());

  /// Ekranda gösterilen tam sayı.
  int displayOf(String heroId) => scoreOf(heroId).floor();

  double disobeyChanceOf(String heroId) => disobeyChanceFor(scoreOf(heroId));
  double statFactorOf(String heroId) => bondStatFactor(scoreOf(heroId));

  /// Henüz kaydı olmayan kahramanlar için saat başlatılır (hiç
  /// götürülmeyenler de günden güne düşsün).
  void ensure(Iterable<String> heroIds) {
    final missing = [
      for (final id in heroIds)
        if (!_s.data.bond.containsKey(id)) id,
    ];
    if (missing.isEmpty || !_s.ready) return;
    _s.call('bond_ensure', {'heroes': missing});
  }

  Future<void> load() async {}
}
