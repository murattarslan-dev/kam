/// Savaşlar arası can (Murat 12 Ara, güncel hız 17:12).
///
/// - Kahraman savaştan kalan canıyla çıkar, sonraki savaşa o canla girer.
/// - Can 2500/sn dolar (statlar ×100 ölçekte, Murat 18 Ara) (herkes için aynı; araştırma düğümleri sonra).
/// - Ayrı "ölü" durumu yok: ölen kahraman savaş bittikten 1 sn sonra 2500
///   canla dirilir, canı ne kadarsa onunla savaşa alınabilir.
/// - Savaş içi evrimde can yüzdesi korunur; çıkışta 1. kademe canına aynı
///   oranla döner.
/// - Hızlandırma: ödüllü reklamla bir kahraman, kristalle tüm kadro anında
///   dolar. Kristal bedeli sabit değil, dolacak can kadar (Murat 19 Ara):
///   kendiliğinden dolması 1 dakika sürecek can başına 1 kristal. Reklam
///   henüz yok; test derlemesinde doldurma ücretsiz.
///
/// Kurallar ortak pakette (packages/kam_core), can kaydı sunucuda; savaş
/// sonunu ve doldurmayı sunucu yazar.
library;

import 'package:flutter/foundation.dart';
import 'package:kam_engine/kam_engine.dart';

import '../server/game_server.dart';

export 'package:kam_core/kam_core.dart' show HealthRules;

/// Kahramanların savaş dışındaki canı (sunucudaki verinin okuma yüzü).
/// Kaydı olmayan kahraman tam canlı.
class HeroHealth extends ChangeNotifier {
  HeroHealth._() {
    GameServer.instance.addListener(notifyListeners);
  }

  static final HeroHealth instance = HeroHealth._();

  static GameServer get _s => GameServer.instance;

  /// [maxHp] (1. kademe, seviye ve uyum dahil) üstünden şu anki can.
  int hpOf(String heroId, int maxHp) =>
      _s.data.hpOf(heroId, maxHp, _s.now());

  double ratioOf(String heroId, int maxHp) =>
      maxHp <= 0 ? 1 : hpOf(heroId, maxHp) / maxHp;

  /// Tam dolmasına kalan süre.
  Duration timeToFull(String heroId, int maxHp) =>
      _s.data.timeToFull(heroId, maxHp, _s.now());

  bool isFull(String heroId, int maxHp) => hpOf(heroId, maxHp) >= maxHp;

  /// Tam cana eksik kalan can.
  int missingOf(String heroId, int maxHp) => maxHp - hpOf(heroId, maxHp);

  /// [heroes] için kristalle doldurma bedeli (dolacak can kadar).
  int healCost(Iterable<HeroDef> heroes) =>
      _s.data.healCost(heroes, _s.now());

  Future<void> load() async {}

  /// Ödüllü reklam: bir kahraman anında dolar.
  Future<bool> fill(String heroId) async =>
      (await _s.call('heal_ad', {'hero': heroId})).ok;

  /// Kristal: verilen kadro anında dolar; bedel sunucuda düşülür.
  Future<bool> fillWithCrystals(Iterable<String> heroIds) async =>
      (await _s.call('heal_crystals', {'heroes': heroIds.toList()})).ok;
}
