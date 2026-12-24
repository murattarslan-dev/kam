/// Turnuva kuralları (Murat 20 Ara: turnuva bir şablon; her turnuvanın
/// takvimi, ödülü ve kuralları `events.config`'te). Lig ve eleme iskeleti
/// sabit; kurallar katılım koşulu, bilet, can anahtarı ve takım/element
/// kısıtıdır. Turnuva savaşları hiçbir zaman ganimet vermez.
library;

import 'dart:math';

import 'package:kam_engine/kam_engine.dart';

import 'battle_session.dart';
import 'market.dart';
import 'player.dart';
import 'progress_rules.dart';
import 'stickers.dart';

/// Ligde sunulan rakibin oyuncuya göre gücü.
enum OfferTier {
  /// Belirgin biçimde üstte: kendini gösterme fırsatı.
  strong,

  /// Biraz üstte.
  above,

  /// Denk.
  even,

  /// Altta.
  weak,
}

/// Turnuvanın bitişindeki yer (ödül basamağı). Oyuncu yalnız en yüksek
/// basamağının ödülünü alır.
enum TourPlace {
  champion,
  finalist,
  semifinalist,
  quarterfinalist,

  /// Lig 9.-50. (final yoksa 1.-50.).
  league,

  /// En az bir savaş yapan herkes.
  joined,
}

/// Turnuva ödülü (Murat 22 Ara: tablo onaylı). Bitince posta kutusuna
/// gelir; oyuncu postadan alır (`mail_claim`).
class TourPrize {
  const TourPrize({
    this.crystals = 0,
    this.akce = 0,
    this.shards = 0,
    this.heroes = const {},
    this.sticker,
  });

  final int crystals;
  final int akce;

  /// Seçmeli parça: oyuncu hangi kahramana gideceğini seçer.
  final int shards;

  /// Belirli kahramanların parçaları (kahraman → adet; hediye kodu).
  final Map<String, int> heroes;

  /// Çıkartma seti.
  final String? sticker;

  Map<String, Object?> toJson() => {
    if (crystals > 0) 'crystals': crystals,
    if (akce > 0) 'akce': akce,
    if (shards > 0) 'shards': shards,
    if (heroes.isNotEmpty) 'heroes': heroes,
    if (sticker != null) 'sticker': sticker,
  };

  factory TourPrize.fromJson(Map<String, Object?> j) {
    int i(String k) => max(0, (j[k] as num?)?.toInt() ?? 0);
    return TourPrize(
      crystals: i('crystals'),
      akce: i('akce'),
      shards: i('shards'),
      heroes: {
        for (final e in (j['heroes'] as Map? ?? const {}).entries)
          if (e.value case final num n when n >= 1) '${e.key}': n.toInt(),
      },
      sticker: j['sticker'] as String?,
    );
  }

  /// Elle yazılmış ödülü denetleyerek okur (hediye kodu tablosu): yanlış
  /// yazılmış alan, kahraman ya da çıkartma `bad_prize` verir; böylece kod
  /// boşa harcanmaz.
  factory TourPrize.checked(Object? json) {
    const bad = GameRuleError('bad_prize');
    if (json is! Map || json.isEmpty) throw bad;
    bool count(Object? v) => v is num && v >= 1 && v == v.truncate();
    for (final e in json.entries) {
      final v = e.value;
      final ok = switch (e.key) {
        'crystals' || 'akce' || 'shards' => count(v),
        'heroes' =>
          v is Map &&
              v.isNotEmpty &&
              v.entries.every(
                (h) => coreHeroById.containsKey(h.key) && count(h.value),
              ),
        'sticker' => stickerSetById.containsKey(v),
        _ => false,
      };
      if (!ok) throw bad;
    }
    return TourPrize.fromJson(json.cast<String, Object?>());
  }
}

/// Hesabını Google ya da Apple'a bağlayan oyuncunun tek seferlik ödülü.
const linkPrize = TourPrize(crystals: 100);

/// Bir turnuvanın kuralları (`events.config`). Eksik alan varsayılanı alır.
class TourRules {
  const TourRules({
    this.tickets = 5,
    this.adTickets = 1,
    this.remainingHp = false,
    this.minKamLevel = 0,
    this.minPower = 0,
    this.feeAkce = 0,
    this.teams = const {},
    this.elements = const {},
    this.points = defaultPoints,
    this.refreshBase = 100,
    this.refreshMax = 1000,
    this.prizes = defaultPrizes,
  });

  /// Günlük bilet (Türkiye günüyle yenilenir).
  final int tickets;

  /// Ödüllü reklamla günde alınabilecek ek bilet.
  final int adTickets;

  /// Can anahtarı: false tam canla savaş, true kalan canla devam et.
  final bool remainingHp;

  /// Katılım koşulları (0: koşul yok).
  final int minKamLevel;
  final int minPower;

  /// Giriş ücreti (ilk katılımda bir kez).
  final int feeAkce;

  /// Takım ve element kısıtları (boş: hepsi serbest).
  final Set<Team> teams;
  final Set<HeroElement> elements;

  /// Rakibe göre puan: (galibiyet, yenilgi).
  final Map<OfferTier, (int, int)> points;

  /// Rakip listesini yenileme bedeli: base, 2×base, 4×base… en çok max.
  final int refreshBase;
  final int refreshMax;

  final Map<TourPlace, TourPrize> prizes;

  static const defaultPrizes = {
    TourPlace.champion: TourPrize(
      crystals: 500,
      shards: 30,
      sticker: 'nardugan',
    ),
    TourPlace.finalist: TourPrize(
      crystals: 300,
      shards: 20,
      sticker: 'nardugan',
    ),
    TourPlace.semifinalist: TourPrize(
      crystals: 200,
      shards: 15,
      sticker: 'nardugan',
    ),
    TourPlace.quarterfinalist: TourPrize(
      crystals: 100,
      shards: 10,
      sticker: 'nardugan',
    ),
    TourPlace.league: TourPrize(akce: 10000, shards: 5, sticker: 'nardugan'),
    TourPlace.joined: TourPrize(akce: 2000, sticker: 'nardugan'),
  };

  /// Onaylı puanlar (Murat 20 Ara 14:06): çok güçlü +50/−5, denk +30/−10,
  /// zayıf +15/−15; biraz güçlü arada.
  static const defaultPoints = {
    OfferTier.strong: (50, 5),
    OfferTier.above: (40, 8),
    OfferTier.even: (30, 10),
    OfferTier.weak: (15, 15),
  };

  factory TourRules.fromJson(Map<String, Object?>? j) {
    j ??= const {};
    int i(String k, int def) => (j![k] as num?)?.toInt() ?? def;
    final entry = (j['entry'] as Map?)?.cast<String, Object?>() ?? const {};
    int e(String k) => (entry[k] as num?)?.toInt() ?? 0;
    final pts = Map.of(defaultPoints);
    final raw = (j['points'] as Map?)?.cast<String, Object?>() ?? const {};
    for (final t in OfferTier.values) {
      final v = raw[t.name];
      if (v is List && v.length == 2) {
        pts[t] = ((v[0] as num).toInt(), (v[1] as num).toInt());
      }
    }
    final prizes = Map.of(defaultPrizes);
    final rawPrizes = (j['prizes'] as Map?) ?? const {};
    for (final p in TourPlace.values) {
      if (rawPrizes[p.name] case final Map v) {
        prizes[p] = TourPrize.fromJson(v.cast<String, Object?>());
      }
    }
    return TourRules(
      prizes: prizes,
      tickets: i('tickets', 5),
      adTickets: i('ad_tickets', 1),
      remainingHp: j['health'] == 'remaining',
      minKamLevel: e('min_kam_level'),
      minPower: e('min_power'),
      feeAkce: e('fee_akce'),
      teams: {
        for (final t in (j['teams'] as List? ?? const []))
          if (Team.values.asNameMap()[t] case final v?) v,
      },
      elements: {
        for (final t in (j['elements'] as List? ?? const []))
          if (HeroElement.values.asNameMap()[t] case final v?) v,
      },
      points: pts,
      refreshBase: i('refresh_base', 100),
      refreshMax: i('refresh_max', 1000),
    );
  }

  /// Gün içindeki [n]. yenilemenin bedeli (0'dan sayılır).
  int refreshCost(int n) => min(refreshMax, refreshBase * (1 << min(n, 20)));

  /// Kahraman turnuvanın takım/element kısıtına uyuyor mu.
  bool allows(HeroDef h) =>
      (teams.isEmpty || teams.contains(h.team)) &&
      (elements.isEmpty || elements.contains(h.element));
}

/// Katılım koşulları (seviye, güç). Karşılanmazsa kural hatası.
void checkTourEntry(PlayerData d, TourRules r, int now) {
  if (d.kamLevel < r.minKamLevel) throw const GameRuleError('entry_level');
  if (r.minPower > 0 && d.warPower(now) < r.minPower) {
    throw const GameRuleError('entry_power');
  }
}

/// Turnuva takımı: sahiplik, takım/element kısıtı; can anahtarına göre
/// tam ya da kalan canla.
SideSetup tourSide(
  PlayerData d,
  Object? team,
  TourRules r,
  int now, {
  bool? fullHp,
}) {
  if (team is List) {
    for (final id in team) {
      final h = id is String ? coreHeroById[id] : null;
      if (h != null && !r.allows(h)) throw const GameRuleError('team_rule');
    }
  }
  return pvpSide(d, team, fullHp: fullHp ?? !r.remainingHp, now: now);
}

/// Bir sıralama adayı: güç sırası puana, eşitlikte savaş gücüne göre.
class TourCandidate {
  const TourCandidate(this.id, this.points, this.power);

  final String id;
  final int points;
  final int power;
}

/// Bir biletle sunulan 5 rakip (Murat 20 Ara 13:36, 14:06): 1 çok güçlü,
/// 1 biraz güçlü, 2 denk, 1 zayıf. Aday azsa eksik yerler en yakın
/// kalanlarla, gerçek konumlarına göre etiketlenerek dolar.
List<(String, OfferTier)> pickOffers({
  required String me,
  required int myPoints,
  required int myPower,
  required List<TourCandidate> others,
  required Random rng,
}) {
  int cmp(TourCandidate a, TourCandidate b) {
    final p = b.points.compareTo(a.points);
    return p != 0 ? p : b.power.compareTo(a.power);
  }

  final all = [
    ...others.where((c) => c.id != me),
    TourCandidate(me, myPoints, myPower),
  ]..sort(cmp);
  final at = all.indexWhere((c) => c.id == me);
  final above = all.sublist(0, at); // en güçlüden bana doğru
  final below = all.sublist(at + 1); // bana en yakından en zayıfa
  final used = <String>{};
  final out = <(String, OfferTier)>[];

  void take(TourCandidate? c, OfferTier t) {
    if (c == null || used.contains(c.id)) return;
    used.add(c.id);
    out.add((c.id, t));
  }

  T? pick<T>(List<T> l) => l.isEmpty ? null : l[rng.nextInt(l.length)];

  // Çok güçlü: üsttekilerin en güçlü üçte biri; biraz güçlü: bana en
  // yakın üçte biri.
  if (above.isNotEmpty) {
    final third = max(1, (above.length / 3).ceil());
    take(pick(above.sublist(0, third)), OfferTier.strong);
    final near = above
        .sublist(above.length - third)
        .where((c) => !used.contains(c.id));
    take(pick(near.toList()), OfferTier.above);
  }
  // Zayıf: alttakilerden rastgele (bana en yakın yarı hariç, yoksa hepsi).
  if (below.isNotEmpty) {
    final far = below.length > 2 ? below.sublist(below.length ~/ 2) : below;
    take(pick(far), OfferTier.weak);
  }
  // Denkler: konumca bana en yakın iki kişi.
  final byDistance = [
    for (var i = 0; i < all.length; i++)
      if (i != at && !used.contains(all[i].id)) (i, all[i]),
  ]..sort((x, y) => (x.$1 - at).abs().compareTo((y.$1 - at).abs()));
  for (final (_, c) in byDistance) {
    if (out.where((o) => o.$2 == OfferTier.even).length >= 2) break;
    take(c, OfferTier.even);
  }
  // Hâlâ eksikse en yakın kalanlarla doldur.
  for (final (i, c) in byDistance) {
    if (out.length >= 5) break;
    take(
      c,
      i < at ? OfferTier.above : (i > at ? OfferTier.weak : OfferTier.even),
    );
  }
  const order = OfferTier.values;
  out.sort((a, b) => order.indexOf(a.$2).compareTo(order.indexOf(b.$2)));
  return out.take(5).toList();
}

/// Lig maçının puan değişimi; yenilgide puan sıfırın altına inmez.
int tourDelta(TourRules r, OfferTier tier, bool won, int points) {
  final (w, l) = r.points[tier] ?? r.points[OfferTier.even]!;
  return won ? w : -min(points, l);
}

extension TourHealth on PlayerData {
  /// Ödülü envantere işler. Seçmeli parça, sandıktakiler gibi oyuncu
  /// kahramanını seçince verilir.
  Set<String> grantPrize(TourPrize p) {
    crystals += p.crystals;
    akce += p.akce;
    chestChoice += p.shards;
    if (stickerSetById.containsKey(p.sticker)) grantStickerSet(p.sticker!);
    return addShards(p.heroes);
  }

  /// Yalnız can işlenir (ganimet, XP, uyum yok): "kalan canla devam et"
  /// turnuvasında savaşın sonu, sıralama savaşından çıkış.
  void applyBattleHp(BattleState s, Side me, int now) {
    for (final u in s.sideOf(me).units) {
      final h = coreHeroById[u.def.id];
      if (h == null) continue;
      final m = maxHp(h, now);
      final ratio = u.sacrificed
          ? 1 / max(1, m)
          : (u.isAlive ? u.hpRatio.clamp(0.0, 1.0) : 0.0);
      final hp = (m * ratio).round();
      health[h.id] = hp <= 0
          ? (min<int>(HealthRules.reviveHp, m), now + HealthRules.reviveDelayMs)
          : (hp, now);
    }
  }
}

/// İki tarafı da botun oynadığı savaş (turnuva finalinde kimse gelmedi):
/// sunucu baştan sona oynatır, hamleler izleyiciler için günlüğe yazılır.
MoveOutcome autoBattle(BattleSetup setup, BotPersonality personality) {
  final battle = Battle.start(setup);
  final moves = <LoggedMove>[];
  final bots = {
    for (final s in Side.values)
      s: Bot(s, personality: personality, seed: setup.seed + s.index),
  };
  var n = 0;
  var guard = 0;
  final st = battle.state;
  while (!st.isOver && guard++ < 4000) {
    final side = st.pendingRetreat != null
        ? st.pendingRetreat!.other
        : st.current;
    final BattleAction a = st.pendingRetreat != null
        ? RetreatAnswer(side, allow: true)
        : (guard > 3000 ? Pass(side) : bots[side]!.next(battle, <String>{}));
    final r = battle.apply(a);
    if (!r.accepted) {
      final p = battle.apply(Pass(side));
      if (!p.accepted) break;
      moves.add(LoggedMove(++n, Pass(side), st.hash, bot: true));
      continue;
    }
    moves.add(LoggedMove(++n, a, st.hash, bot: true));
  }
  return MoveOutcome(moves, battle);
}
