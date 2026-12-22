/// Sohbet çıkartmaları (Murat 20-21 Ara). Bir set ya herkese açıktır
/// (varsayılan), ya bir etkinlikte kazanılır, ya da kristalle alınır.
/// Çıkartma kimliği `<set>_<sıra>` biçimindedir (ör. `insan_3`); sohbette
/// mesaj gövdesi olarak `:stk:<kimlik>:` gider. Sunucu (veritabanı
/// tetikleyicisi `sticker_guard`) gönderenin seti sahiplenip
/// sahiplenmediğini player_state.data->'stickers' üzerinden denetler;
/// varsayılan set adları orada da yazılıdır
/// (supabase/migrations/20261221060000_stickers.sql).
library;

/// Setin nasıl açıldığı.
enum StickerUnlock {
  /// Herkese açık.
  varsayilan,

  /// Etkinlikte görevle kazanılır, sonra kalıcıdır.
  etkinlik,

  /// Kristalle alınır.
  satin,
}

class StickerSet {
  const StickerSet({
    required this.id,
    required this.unlock,
    required this.count,
    this.price = 0,
    this.event,
  });

  final String id;
  final StickerUnlock unlock;

  /// Setteki çıkartma sayısı (1..count).
  final int count;

  /// Kristal bedeli (yalnız [StickerUnlock.satin]).
  final int price;

  /// Kazanıldığı etkinlik (yalnız [StickerUnlock.etkinlik]).
  final String? event;

  List<String> get stickers => [for (var i = 1; i <= count; i++) '${id}_$i'];
}

/// Kristal setlerinin bedeli (sandık 100, kahraman paketi 300 kristal).
const stickerSetPrice = 120;

const stickerSets = <StickerSet>[
  StickerSet(id: 'insan', unlock: StickerUnlock.varsayilan, count: 8),
  StickerSet(
    id: 'nevruz',
    unlock: StickerUnlock.etkinlik,
    count: 4,
    event: 'nevruz',
  ),
  // Yeni Yıl Turnuvası'nın ödülü; postadan alınır.
  StickerSet(
    id: 'nardugan',
    unlock: StickerUnlock.etkinlik,
    count: 4,
    event: 'yeni_yil_2027',
  ),
  StickerSet(
    id: 'tepegoz',
    unlock: StickerUnlock.satin,
    count: 6,
    price: stickerSetPrice,
  ),
  StickerSet(
    id: 'sahmeran',
    unlock: StickerUnlock.satin,
    count: 6,
    price: stickerSetPrice,
  ),
  StickerSet(
    id: 'alkarisi',
    unlock: StickerUnlock.satin,
    count: 6,
    price: stickerSetPrice,
  ),
];

final stickerSetById = {for (final s in stickerSets) s.id: s};

const _prefix = ':stk:';

/// Çıkartmanın sohbet gövdesi.
String stickerBody(String stickerId) => '$_prefix$stickerId:';

final _bodyRe = RegExp(r'^:stk:([a-z]+)_(\d+):$');

/// Gövde bir çıkartmaysa (ve katalogda varsa) kimliği, değilse null.
String? stickerOf(String body) {
  final m = _bodyRe.firstMatch(body.trim());
  if (m == null) return null;
  final set = stickerSetById[m.group(1)];
  final n = int.parse(m.group(2)!);
  if (set == null || n < 1 || n > set.count) return null;
  return '${set.id}_$n';
}

/// Çıkartmanın seti.
StickerSet? stickerSetOf(String stickerId) =>
    stickerSetById[stickerId.substring(0, stickerId.lastIndexOf('_'))];
