/// Pazar rafları (Murat 20 Ara): bizim akçe ya da başka malzemeyle sattığımız
/// günlük raflar. Her gün yenilenir; her rafın günlük alım sınırı var.
///
/// Raflar takastan ucuzdur (takasta %30 bedel var): oyuncu önce rafa ve oba
/// tekliflerine bakar, bulamadığını takastan alır.
///
/// Gün Türkiye saatine göre; satın alım sayıları sunucuda.
library;

import 'package:flutter/foundation.dart';
import 'package:kam_core/kam_core.dart';

import '../server/game_server.dart';

export 'package:kam_core/kam_core.dart' show ShelfOffer, ShelfResult;

/// Günlük raflar: liste ortak kuraldan (her gün değişen karışım), alınan
/// adetler ve satın alma sunucuda. Türkiye saatiyle gece yarısı yenilenir.
class Shelves extends ChangeNotifier {
  Shelves._() {
    GameServer.instance.addListener(notifyListeners);
  }

  static final Shelves instance = Shelves._();

  static GameServer get _s => GameServer.instance;

  static Duration untilRefresh() => ShelfRules.untilRefresh(_s.now());

  List<ShelfOffer> get today => _s.data.shelfOffers(_s.now());

  /// Bugün kristalle yenileme hakkı kaldı mı.
  bool get canRefresh => _s.data.shelfRefreshLeft(_s.now()) > 0;

  /// Bu haftanın parça kesesi duruyor mu.
  bool get pouchAvailable => _s.data.pouchAvailable(_s.now());

  /// Kesede seçilebilen kahraman mı (siluet olanlar seçilemez).
  bool pouchAllows(String heroId) => _s.data.revealed(heroId);

  Future<ShelfResult> refresh() async =>
      _result(await _s.call('shelf_refresh'));

  Future<ShelfResult> buyPouch(String heroId, {Set<String>? opened}) async {
    final r = await _s.call('pouch_buy', {'hero': heroId});
    if (r.ok) opened?.addAll(r.opened);
    return _result(r);
  }

  static ShelfResult _result(GameReply r) => r.ok
      ? ShelfResult.ok
      : r.error == 'sold_out'
      ? ShelfResult.soldOut
      : ShelfResult.notEnough;

  int leftOf(ShelfOffer o) => _s.data.shelfLeft(o, _s.now());

  Future<void> load() async {}

  Future<ShelfResult> buy(ShelfOffer o, {Set<String>? opened}) async {
    if (leftOf(o) <= 0) return ShelfResult.soldOut;
    final r = await _s.call('shelf_buy', {'offer': o.id});
    if (r.error == 'sold_out') return ShelfResult.soldOut;
    if (!r.ok) return ShelfResult.notEnough;
    opened?.addAll(r.opened);
    return ShelfResult.ok;
  }
}
