import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../ui_assets.dart';

/// 9-slice çizim: köşeler sabit, kenarlar ve orta kutuya göre uzar.
///
/// Flutter'ın `centerSlice` özelliği yerine kendi çizimimiz: Android'deki
/// çizim motorunda ölçekli görselle `centerSlice` görseli uzatmıyor, panel
/// kendi boyunda kalıp içerik dışarı taşıyordu. Burada dokuz parça tek tek
/// `drawImageRect` ile çizilir; her platformda aynı sonuç.
class NineSlice extends StatefulWidget {
  const NineSlice(this.asset, {super.key, this.child, this.scale});

  final UiAsset asset;
  final Widget? child;

  /// Görselin kendi ölçeği yerine (ör. aynı paneli daha ince kenarlı küçük
  /// bir kutuda kullanmak için).
  final double? scale;

  @override
  State<NineSlice> createState() => _NineSliceState();
}

class _NineSliceState extends State<NineSlice> {
  ui.Image? _image;
  ImageStream? _stream;
  late final _listener = ImageStreamListener((info, _) {
    if (mounted) setState(() => _image = info.image);
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(NineSlice old) {
    super.didUpdateWidget(old);
    if (old.asset != widget.asset) _resolve();
  }

  void _resolve() {
    final stream = AssetImage(
      widget.asset.path,
    ).resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _NineSlicePainter(
      _image,
      widget.asset.slice!,
      widget.scale ?? widget.asset.scale,
    ),
    child: widget.child,
  );
}

class _NineSlicePainter extends CustomPainter {
  _NineSlicePainter(this.image, this.slice, this.scale);

  final ui.Image? image;

  /// Ortadaki uzayan bölge, görsel pikseli.
  final Rect slice;

  /// Görsel pikseli / ekran noktası; 0 ise kutu yüksekliğine oturur.
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final img = image;
    if (img == null || size.isEmpty) return;
    final w = img.width.toDouble(), h = img.height.toDouble();
    // Kaynak kenar kalınlıkları (piksel).
    final sl = slice.left, st = slice.top;
    final sr = w - slice.right, sb = h - slice.bottom;
    // Hedef kenarlar (nokta); kutu küçükse orantılı daralır.
    // scale 0: görselin yüksekliği kutunun yüksekliğine oturur, uçlar
    // oranını korur, yalnız orta yatayda uzar (rozetler).
    var k = scale > 0 ? 1 / scale : size.height / h;
    final needW = (sl + sr) * k, needH = (st + sb) * k;
    if (needW > size.width) k *= size.width / needW;
    if (needH > size.height) k *= size.height / needH;
    final dl = sl * k, dt = st * k, dr = sr * k, db = sb * k;

    final xs = [0.0, sl, w - sr, w];
    final ys = [0.0, st, h - sb, h];
    final dxs = [0.0, dl, size.width - dr, size.width];
    final dys = [0.0, dt, size.height - db, size.height];
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        final src = Rect.fromLTRB(xs[c], ys[r], xs[c + 1], ys[r + 1]);
        final dst = Rect.fromLTRB(dxs[c], dys[r], dxs[c + 1], dys[r + 1]);
        if (src.isEmpty || dst.isEmpty) continue;
        canvas.drawImageRect(img, src, dst, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_NineSlicePainter old) =>
      old.image != image || old.slice != slice || old.scale != scale;
}
