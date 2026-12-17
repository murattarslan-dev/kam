import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme.dart';

/// Işıltılı yükleme dolgusu: köz turuncusundan altına geçen gradyan,
/// üzerinden kayan parıltı, ucunda kıvılcımlar. Hepsi kodla çizilir;
/// çerçeve ayrı (9-slice görsel).
class GlowFill extends StatefulWidget {
  const GlowFill({super.key, required this.value, this.calm = false});

  /// 0-1 arası doluluk.
  final double value;

  /// Sakin kip (seviye ve ses çubukları, Murat 17 Ara): kayan ışık bandı ve
  /// kıvılcım yok, dolum hissi vermez; yalnız yerinde hafifçe parıldar.
  final bool calm;

  @override
  State<GlowFill> createState() => _GlowFillState();
}

class _GlowFillState extends State<GlowFill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _GlowPainter(_c, widget.value, calm: widget.calm),
      size: Size.infinite,
    ),
  );
}

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.anim, this.value, {this.calm = false})
    : super(repaint: anim);

  final Animation<double> anim;
  final double value;
  final bool calm;

  static const _sparks = 14;

  @override
  void paint(Canvas canvas, Size size) {
    final v = value.clamp(0.0, 1.0);
    if (v <= 0 || size.isEmpty) return;
    final t = anim.value;
    final w = size.width * v, h = size.height;
    final r = Radius.circular(h / 2.5);
    final fill = RRect.fromLTRBR(0, 0, w, h, r);

    // Dolgunun altında hafif köz hâlesi.
    canvas.drawRRect(
      fill,
      Paint()
        ..color = KamColors.ember.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    // Gradyan: koyu köz → köz → altın (yüzde göre, uzunluktan bağımsız).
    canvas.drawRRect(
      fill,
      Paint()
        ..shader = const LinearGradient(
          colors: [KamColors.emberDark, KamColors.ember, KamColors.gold],
          stops: [0, 0.55, 1],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    if (calm) {
      _paintCalm(canvas, fill, w, h, t);
      return;
    }

    canvas.save();
    canvas.clipRRect(fill);
    // Üst parlaklık şeridi.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h * 0.45),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFFFF4D6).withValues(alpha: 0.55),
            const Color(0x00FFF4D6),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h * 0.45)),
    );
    // Kayan parıltı: dolgunun solundan sağına geçen eğik ışık bandı.
    final band = math.max(h * 3, 40.0);
    final x = -band + (w + band * 2) * t;
    final glare = Rect.fromLTWH(x - band / 2, 0, band, h);
    canvas.drawRect(
      glare,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0x00FFFFFF),
            const Color(0xFFFFF8E8).withValues(alpha: 0.75),
            const Color(0x00FFFFFF),
          ],
          stops: const [0, 0.5, 1],
          transform: const GradientRotation(-0.35),
        ).createShader(glare)
        ..blendMode = BlendMode.plus,
    );
    canvas.restore();

    // Uçta parlayan köz.
    final tip = Offset(w, h / 2);
    final pulse = 0.85 + 0.15 * math.sin(t * math.pi * 8);
    canvas.drawCircle(
      tip,
      h * 0.9 * pulse,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFF2C8).withValues(alpha: 0.95),
            KamColors.ember.withValues(alpha: 0.5),
            KamColors.ember.withValues(alpha: 0),
          ],
          stops: const [0, 0.4, 1],
        ).createShader(Rect.fromCircle(center: tip, radius: h * 0.9 * pulse))
        ..blendMode = BlendMode.plus,
    );

    // Kıvılcımlar: uçtan geriye ve yukarı savrulup söner. Her kıvılcımın
    // yolu sabit, yalnız zaman döner; rastgelelik yok, kare kare aynı.
    final spark = Paint()..blendMode = BlendMode.plus;
    for (var i = 0; i < _sparks; i++) {
      final seed = i * 12.9898;
      final rnd1 = _frac(math.sin(seed) * 43758.5453);
      final rnd2 = _frac(math.sin(seed * 1.7) * 24634.6345);
      final rnd3 = _frac(math.sin(seed * 2.3) * 13579.2468);
      final life = _frac(t * (1.6 + rnd3) + rnd1); // 0→1
      final dx = -life * (h * 2.5 + rnd2 * h * 3);
      final dy = -life * (h * 0.6 + rnd1 * h * 1.6) * (rnd3 > 0.3 ? 1 : -0.6);
      final p = tip + Offset(dx, dy + (rnd2 - 0.5) * h * 0.6);
      if (p.dx < 0) continue;
      final fade = 1 - life;
      final size = (0.8 + rnd2 * 1.4) * fade + 0.3;
      spark.color = Color.lerp(
        const Color(0xFFFFF3C4),
        KamColors.ember,
        life,
      )!.withValues(alpha: fade * 0.95);
      canvas.drawCircle(p, size, spark);
    }
  }

  /// Sakin parıltı: üst ışık şeridi yerinde yavaşça kısılıp açılır;
  /// hareket eden band, uç közü ve kıvılcım yok.
  void _paintCalm(Canvas canvas, RRect fill, double w, double h, double t) {
    final breath = 0.5 + 0.5 * math.sin(t * math.pi * 2);
    canvas.save();
    canvas.clipRRect(fill);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h * 0.5),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFFFF4D6).withValues(alpha: 0.35 + 0.25 * breath),
            const Color(0x00FFF4D6),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h * 0.5)),
    );
    canvas.restore();
  }

  static double _frac(double x) => x - x.floorToDouble();

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.value != value || old.calm != calm;
}
