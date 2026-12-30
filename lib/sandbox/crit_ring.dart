/// Kritik zamanlama halkası (Murat 30 Ara): kritik vuruş hemen inmez.
/// Hedefin üstünde nişangah (dört kenarından merkeze çizgi uzanan halka,
/// Murat 30 Ara) büyüyüp küçülür; oyuncu dokunduğu andaki genişliği
/// çarpanı verir (en geniş ×1,5, en dar ×2,5). Hiç dokunmazsa ×1,5.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/audio/sfx.dart';
import '../app/l10n/tx.dart';
import '../app/theme.dart';
import 'texts.dart';

/// Halkanın hareketi ve çarpanı.
abstract final class CritRingTiming {
  /// En genişten en dara (ve geriye) süre.
  static const sweep = Duration(milliseconds: 700);

  /// Dokunulmazsa halkanın kaç kez daralıp genişleyeceği.
  static const cycles = 3;

  static const Duration total = Duration(milliseconds: 700 * 2 * cycles);

  /// Saldır düğmesine çift dokunuş halkayı harcamasın.
  static const grace = Duration(milliseconds: 250);

  /// Halkanın darlığı: 0 en geniş, 1 en dar. Sabit hızla gider gelir ki uçta
  /// bekleyip kolaylaşmasın.
  static double tightness(Duration t) {
    final k = t.inMicroseconds / sweep.inMicroseconds % 2;
    return k <= 1 ? k : 2 - k;
  }

  static int percent(double tightness) =>
      (Rules.critRingMin + (Rules.critRingMax - Rules.critRingMin) * tightness)
          .round();
}

class CritRing extends StatefulWidget {
  const CritRing({
    super.key,
    required this.center,
    required this.radius,
    required this.onDone,
  });

  /// Hedef kahramanın gövdesi (bu bileşenin alanında).
  final Offset center;

  /// Halkanın en geniş yarıçapı.
  final double radius;

  /// Tutturulan çarpan (yüzde); bir kez çağrılır.
  final ValueChanged<int> onDone;

  @override
  State<CritRing> createState() => _CritRingState();
}

class _CritRingState extends State<CritRing> with TickerProviderStateMixin {
  late final AnimationController _move =
      AnimationController(vsync: this, duration: CritRingTiming.total)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) _finish(Rules.critRingMin);
        });

  /// Dokunuştan sonra çarpanın okunacağı kısa duraklama.
  late final AnimationController _hold =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 450),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.onDone(_result!);
      });

  int? _result;

  Duration get _t => CritRingTiming.total * _move.value;

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
    _move.forward();
  }

  @override
  void dispose() {
    _move.dispose();
    _hold.dispose();
    super.dispose();
  }

  void _tap() {
    if (_result != null || _t < CritRingTiming.grace) return;
    _finish(CritRingTiming.percent(CritRingTiming.tightness(_t)));
  }

  void _finish(int percent) {
    if (_result != null) return;
    _move.stop();
    HapticFeedback.heavyImpact();
    Sfx.instance.play(SfxSound.guc);
    setState(() => _result = percent);
    _hold.forward();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tx(
      'Kritik vuruş: nişangah daralınca dokun',
      'Critical hit: tap when the crosshair is tight',
    ),
    onTap: _tap,
    child: Listener(
      behavior: HitTestBehavior.opaque,
      // Parmak değdiği an sayılır; kalkmasını beklemek zamanlamayı kaydırır.
      onPointerDown: (_) => _tap(),
      child: AnimatedBuilder(
        animation: Listenable.merge([_move, _hold]),
        builder: (context, _) {
          final r = _result;
          final timedOut = r != null && _move.isCompleted;
          final k = timedOut ? 0.0 : CritRingTiming.tightness(_t);
          return CustomPaint(
            size: Size.infinite,
            painter: _RingPainter(
              center: widget.center,
              radius: widget.radius,
              tightness: k,
              hold: _hold.value,
              result: r,
              title: tx('KRİTİK!', 'CRITICAL!'),
              hint: tx(
                'Nişangah daralınca dokun',
                'Tap when the crosshair is tight',
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.center,
    required this.radius,
    required this.tightness,
    required this.hold,
    required this.result,
    required this.title,
    required this.hint,
  });

  final Offset center;
  final double radius;
  final double tightness;
  final double hold;
  final int? result;
  final String title;
  final String hint;

  /// En dar halkanın en genişe oranı.
  static const _tight = 0.3;

  static const _wideColor = Color(0xFFE8D6B0);
  static const _tightColor = Color(0xFFFFB13B);

  @override
  void paint(Canvas canvas, Size size) {
    // Hedefin çevresi kararır, gövdesi aydınlık kalır.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x00000000), Color(0x33000000), Color(0xA6000000)],
          stops: [0, 0.45, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 2.4)),
    );

    // Dört yönün çizgisi: [from] ve [to] merkeze uzaklık.
    void ticks(double from, double to, Color c, double w) {
      for (final d in const [
        Offset(0, -1),
        Offset(1, 0),
        Offset(0, 1),
        Offset(-1, 0),
      ]) {
        for (final (extra, color) in [
          (2.5, Colors.black.withValues(alpha: 0.55 * c.a)),
          (0.0, c),
        ]) {
          canvas.drawLine(
            center + d * from,
            center + d * to,
            Paint()
              ..strokeWidth = w + extra
              ..strokeCap = StrokeCap.round
              ..color = color,
          );
        }
      }
    }

    // Sabit hedef aralığı: ×1,5 dış çember, ×2,5 iç çember.
    final inner = radius * _tight;
    final band = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: center, radius: radius))
      ..addOval(Rect.fromCircle(center: center, radius: inner));
    canvas.drawPath(band, Paint()..color = const Color(0x2EC8892E));
    void circle(double r, Color c, double w) {
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w + 2.5
          ..color = Colors.black.withValues(alpha: 0.55),
      );
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..color = c,
      );
    }

    circle(radius, _wideColor.withValues(alpha: 0.75), 1.5);
    canvas.drawCircle(center, inner, Paint()..color = const Color(0x40FF5A2A));
    circle(inner, const Color(0xFFFF6A3A), 2.5);

    // Hareketli halka.
    final color = Color.lerp(_wideColor, _tightColor, tightness)!;
    final r = radius + (inner - radius) * tightness;
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..color = color.withValues(alpha: 0.3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    circle(r, color, 4);
    // Çizgiler halkanın biraz dışından başlar, merkeze yaklaşır ama değmez.
    ticks(r * 1.16, r * 0.45, color, 3.5);
    canvas.drawCircle(
      center,
      4.5,
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );
    canvas.drawCircle(center, 3, Paint()..color = const Color(0xFFFF6A3A));
    if (result != null) {
      canvas.drawCircle(
        center,
        r + radius * 0.5 * hold,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = color.withValues(alpha: 1 - hold),
      );
    }

    final percent = result ?? CritRingTiming.percent(tightness);
    final below = center.dy + radius + 10;
    _text(canvas, size, title, center.dy - radius - 38, 24, _tightColor);
    final h = _text(
      canvas,
      size,
      critTimes(percent).trim(),
      below,
      result == null ? 24 : 32,
      color,
    );
    if (result == null) {
      _text(canvas, size, hint, below + h + 2, 15, KamColors.bone);
    }
  }

  double _text(
    Canvas canvas,
    Size size,
    String text,
    double top,
    double fontSize,
    Color color,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: KamFonts.title,
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          color: color,
          shadows: const [
            Shadow(color: Colors.black, blurRadius: 6),
            Shadow(color: Colors.black, blurRadius: 2),
          ],
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.max(0, size.width - 16));
    // Kenardaki hedefte de yazı ekranda kalır.
    double fit(double v, double extent, double max) =>
        v.clamp(8.0, math.max(8.0, max - extent - 8)).toDouble();
    tp.paint(
      canvas,
      Offset(
        fit(center.dx - tp.width / 2, tp.width, size.width),
        fit(top, tp.height, size.height),
      ),
    );
    return tp.height;
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.tightness != tightness ||
      old.hold != hold ||
      old.result != result ||
      old.center != center ||
      old.radius != radius;
}
