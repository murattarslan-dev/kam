/// Savaş alanı kareleri: kahraman × kademe × taraf başına tek WebP sayfası.
///
/// Kareler anim/ hattında (Blender, çapraz 35° kamera) üretilir ve
/// `assets/battle/{id}_{kademe}_{a|b}.webp` + `.json` olarak pakete girer.
/// `a` bizim taraf (sağ üste bakar), `b` rakip (sol alta bakar).
library;

import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:kam_engine/kam_engine.dart';

import 'arena_fx.dart' show arenaMe;

class SpriteMotion {
  const SpriteMotion({
    required this.start,
    required this.count,
    required this.loop,
    this.hit,
    this.mouth,
  });

  final int start;
  final int count;
  final bool loop;

  /// Saldırıda vuruşun (ya da atışın) olduğu kare, 0'dan.
  final int? hit;

  /// Ateşin/lanetin çıktığı nokta (kare içinde, piksel).
  final Offset? mouth;
}

class SpriteSheet {
  SpriteSheet._(this.image, Map<String, dynamic> m)
    : fw = (m['fw'] as num).toDouble(),
      fh = (m['fh'] as num).toDouble(),
      cols = m['cols'] as int,
      fps = (m['fps'] as num).toDouble(),
      ground = _offset(m['ground'])!,
      render = (m['render'] as num?)?.toDouble() ?? renderSize,
      motions = {
        for (final e in (m['motions'] as Map<String, dynamic>).entries)
          e.key: SpriteMotion(
            start: e.value['start'] as int,
            count: e.value['count'] as int,
            loop: e.value['loop'] as bool,
            hit: e.value['hit'] as int?,
            mouth: _offset(e.value['mouth']),
          ),
      };

  /// Karelerin işlendiği kare boyu (hat.py --boyut). Ekrandaki ölçek buna
  /// göre hesaplanır; kırpılmış kareler bu ölçekte durur.
  static const renderSize = 256.0;

  /// Bu sayfanın kare ölçüsü: kahramanlarda [renderSize]. Boss sayfası
  /// (Erlik) daha ayrıntılı işlenip küçük bir değerle yazılır, böylece
  /// ekranda kahramanların birkaç katı boyda çizilir.
  final double render;

  final ui.Image image;
  final double fw;
  final double fh;
  final int cols;
  final double fps;

  /// Kahramanın yere bastığı nokta (kare içinde, piksel).
  final Offset ground;
  final Map<String, SpriteMotion> motions;

  static Offset? _offset(Object? v) => v is List
      ? Offset((v[0] as num).toDouble(), (v[1] as num).toDouble())
      : null;

  bool has(String motion) => motions.containsKey(motion);

  SpriteMotion motion(String name) => motions[name] ?? motions['bekleme']!;

  double duration(String name) => motion(name).count / fps;

  int frameAt(String name, double t) {
    final m = motion(name);
    var f = (t * fps).floor();
    f = m.loop ? f % m.count : f.clamp(0, m.count - 1);
    return m.start + f;
  }

  Rect frameRect(int i) =>
      Rect.fromLTWH((i % cols) * fw, (i ~/ cols) * fh, fw, fh);
}

/// Kare sayfalarını yükler ve saklar. Eksik kademe için en yakın kademenin
/// sayfası, o da yoksa null döner (savaş alanı portreye düşer).
abstract final class SpriteBank {
  static Set<String> _assets = {};
  static final _sheets = <String, SpriteSheet>{};
  static final _loading = <String>{};

  /// Yüklenen her sayfadan sonra çağrılır (ekranı yenilemek için).
  static void Function()? onLoaded;

  static Future<void> init() async {
    if (_assets.isNotEmpty) return;
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    _assets = manifest.listAssets().toSet();
  }

  static bool hasAsset(String path) => _assets.contains(path);

  static String _key(String id, int tier, Side side) =>
      '${id}_${tier}_${side == arenaMe ? 'a' : 'b'}';

  static SpriteSheet? get(String id, int tier, Side side) {
    for (final t in [tier, tier - 1, tier - 2, tier + 1, tier + 2]) {
      if (t < 1 || t > 3) continue;
      final k = _key(id, t, side);
      final s = _sheets[k];
      if (s != null) return s;
      // Yükleniyorsa bu arada yüklü başka kademe gösterilir.
      if (_assets.contains('assets/battle/$k.webp')) _load(k);
    }
    return null;
  }

  static final _portraits = <String, ui.Image>{};

  /// Karesi olmayan kahraman için kademe görseli (yoksa null).
  static ui.Image? portrait(String id, int tier) {
    for (var t = tier; t >= 1; t--) {
      final p = 'assets/ui/heroes/hero_${id}_$t.webp';
      final img = _portraits[p];
      if (img != null) return img;
      if (_assets.contains(p)) {
        _loadPortrait(p);
        return null;
      }
    }
    return null;
  }

  static Future<void> _loadPortrait(String p) async {
    if (!_loading.add(p)) return;
    try {
      final data = await rootBundle.load(p);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(),
        targetHeight: 320,
      );
      _portraits[p] = (await codec.getNextFrame()).image;
      onLoaded?.call();
    } finally {
      _loading.remove(p);
    }
  }

  /// Savaş başında sahnedeki kahramanların sayfalarını önceden yükler.
  static Future<void> preload(Iterable<(String, int, Side)> units) =>
      Future.wait([
        for (final (id, _, side) in units)
          for (var t = 1; t <= 3; t++)
            if (_assets.contains('assets/battle/${_key(id, t, side)}.webp'))
              _load(_key(id, t, side)),
      ]);

  static Future<void> _load(String k) async {
    if (_sheets.containsKey(k) || !_loading.add(k)) return;
    try {
      final meta =
          jsonDecode(await rootBundle.loadString('assets/battle/$k.json'))
              as Map<String, dynamic>;
      final data = await rootBundle.load('assets/battle/$k.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      _sheets[k] = SpriteSheet._(frame.image, meta);
      onLoaded?.call();
    } finally {
      _loading.remove(k);
    }
  }
}
