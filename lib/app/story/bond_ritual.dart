import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../widgets/kam_widgets.dart';
import 'chapter_script.dart';

/// Oynanır bağ dersi (anlatıdaki sırayla): avuca kar al, kar eriyip
/// yaratık suyu içene kadar bekle, burnuna soluk üfle, kulağına gerçek
/// adını fısılda.
class BondRitual extends StatefulWidget {
  const BondRitual({
    super.key,
    required this.creature,
    required this.lang,
    required this.onDone,
  });

  final CastMember? creature;
  final String lang;
  final VoidCallback onDone;

  @override
  State<BondRitual> createState() => _BondRitualState();
}

enum _Step { takeSnow, melt, breathe, name, done }

class _BondRitualState extends State<BondRitual> with TickerProviderStateMixin {
  _Step _step = _Step.takeSnow;
  bool _wrong = false;
  double _drag = 0;

  /// Erime: parmak avuçtayken dolar, kalkınca yavaşça geri iner.
  late final AnimationController _melt =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2200),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _advance(_Step.breathe);
      });

  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  /// Ad seçenekleri (Orhun harfleriyle); ilki doğru, sırası karışık.
  static const _names = ['𐰋𐰇𐰼𐰇', '𐰃𐱃', '𐰖𐰠'];
  static const _order = [1, 0, 2];

  Timer? _later;

  @override
  void dispose() {
    _later?.cancel();
    _melt.dispose();
    _breath.dispose();
    _pulse.dispose();
    super.dispose();
  }

  void _advance(_Step s) {
    if (!mounted) return;
    setState(() {
      _step = s;
      _wrong = false;
    });
    if (s == _Step.done) {
      _later = Timer(const Duration(milliseconds: 1600), widget.onDone);
    }
  }

  double get _glow => switch (_step) {
    _Step.takeSnow => 0.1,
    _Step.melt => 0.1 + 0.3 * _melt.value,
    _Step.breathe => 0.45,
    _Step.name => 0.7,
    _Step.done => 1,
  };

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final hint = switch (_step) {
      _Step.takeSnow => l.bondStep1,
      _Step.melt => l.bondStep2,
      _Step.breathe => l.bondStep3,
      _Step.name => _wrong ? l.bondWrong : l.bondStep4,
      _Step.done => l.bondDone,
    };
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);

    final medal = math.min(
      math.min(size.width * 0.5, size.height * 0.26),
      220.0,
    );
    final medalTop = pad.top + 64;

    return ColoredBox(
      color: const Color(0x99000000),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Soluk: avuçtan yaratığa yükselen buğu.
          AnimatedBuilder(
            animation: _breath,
            builder: (_, _) => _breath.value == 0 || _breath.value == 1
                ? const SizedBox.shrink()
                : CustomPaint(
                    painter: _BreathPainter(
                      _breath.value,
                      from: Offset(size.width / 2, size.height * 0.55),
                      to: Offset(size.width / 2, medalTop + medal * 0.6),
                    ),
                  ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(12, medalTop, 12, pad.bottom + 14),
            child: Column(
              children: [
                // Yaratık: bağ kuruldukça ışığı artar.
                AnimatedBuilder(
                  animation: Listenable.merge([_melt, _pulse]),
                  builder: (_, _) => _CreatureMedallion(
                    member: widget.creature,
                    lang: widget.lang,
                    glow: _glow + 0.05 * _pulse.value,
                    size: medal,
                  ),
                ),
                // Etkileşim alanı: yaratık ile ipucu arasında kalan yer.
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: KeyedSubtree(
                          key: const ValueKey('bond-target'),
                          child: _interaction(),
                        ),
                      ),
                    ),
                  ),
                ),
                KamPanel(
                  child: SizedBox(
                    width: double.infinity,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: Text(
                        hint,
                        key: ValueKey(hint),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.4,
                          color: _wrong ? KamColors.ember : KamColors.bone,
                          fontWeight: _step == _Step.done
                              ? FontWeight.w700
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _interaction() {
    switch (_step) {
      case _Step.takeSnow:
        return GestureDetector(
          onTap: () => _advance(_Step.melt),
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (_, _) => _SnowMound(highlight: _pulse.value),
          ),
        );
      case _Step.melt:
        return Listener(
          onPointerDown: (_) => _melt.forward(),
          onPointerUp: (_) => _releaseMelt(),
          onPointerCancel: (_) => _releaseMelt(),
          child: AnimatedBuilder(
            animation: _melt,
            builder: (_, _) => _Palm(snow: 1 - _melt.value, water: _melt.value),
          ),
        );
      case _Step.breathe:
        return GestureDetector(
          onVerticalDragStart: (_) => _drag = 0,
          onVerticalDragUpdate: (d) {
            _drag += d.delta.dy;
            if (_drag < -70 && !_breath.isAnimating) {
              _breath.forward(from: 0).then((_) => _advance(_Step.name));
            }
          },
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (_, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.translate(
                  offset: Offset(0, -10 * _pulse.value),
                  child: Icon(
                    Icons.keyboard_double_arrow_up_rounded,
                    size: 40,
                    color: KamColors.gold.withValues(
                      alpha: 0.4 + 0.6 * _pulse.value,
                    ),
                  ),
                ),
                const _Palm(snow: 0, water: 0),
              ],
            ),
          ),
        );
      case _Step.name:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final i in _order)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: GestureDetector(
                  onTap: () {
                    if (i == 0) {
                      _advance(_Step.done);
                    } else {
                      setState(() => _wrong = true);
                    }
                  },
                  child: AnimatedBuilder(
                    animation: _pulse,
                    builder: (_, _) => _RuneTile(
                      rune: _names[i],
                      // Gerçek ad hafifçe nefes alır gibi parlar.
                      glow: i == 0 ? _pulse.value : 0,
                    ),
                  ),
                ),
              ),
          ],
        );
      case _Step.done:
        return const Icon(
          Icons.auto_awesome_rounded,
          size: 56,
          color: KamColors.gold,
        );
    }
  }

  void _releaseMelt() {
    if (_melt.isCompleted) return;
    _melt.animateBack(0, duration: const Duration(milliseconds: 1500));
  }
}

class _CreatureMedallion extends StatelessWidget {
  const _CreatureMedallion({
    required this.member,
    required this.lang,
    required this.glow,
    required this.size,
  });

  final CastMember? member;
  final String lang;
  final double glow;
  final double size;

  @override
  Widget build(BuildContext context) {
    final name = member?.name.of(lang) ?? '';
    final placeholder = ColoredBox(
      color: KamColors.leatherLight,
      child: Center(
        child: Text(
          name.isEmpty ? '?' : name.characters.first,
          style: TextStyle(fontSize: size * 0.4, color: KamColors.bronze),
        ),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: KamColors.gold, width: 3),
        boxShadow: [
          BoxShadow(
            color: KamColors.gold.withValues(alpha: glow.clamp(0, 1) * 0.8),
            blurRadius: 20 + 40 * glow,
            spreadRadius: 4 + 10 * glow,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: member?.portrait == null
          ? placeholder
          : Image.asset(
              member!.portrait!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}

class _SnowMound extends StatelessWidget {
  const _SnowMound({required this.highlight});

  final double highlight;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      height: 90,
      child: CustomPaint(painter: _MoundPainter(highlight)),
    );
  }
}

class _MoundPainter extends CustomPainter {
  _MoundPainter(this.highlight);

  final double highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(0, size.height * 0.3, size.width, size.height);
    canvas.drawOval(
      r.inflate(6 + 6 * highlight),
      Paint()
        ..color = KamColors.gold.withValues(alpha: 0.15 + 0.25 * highlight)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawOval(r, Paint()..color = const Color(0xFFE8EEF2));
    final dots = Paint()..color = const Color(0xFFB8C6D0);
    final rnd = math.Random(3);
    for (var i = 0; i < 14; i++) {
      canvas.drawCircle(
        Offset(
          size.width * (0.15 + 0.7 * rnd.nextDouble()),
          size.height * (0.5 + 0.35 * rnd.nextDouble()),
        ),
        2,
        dots,
      );
    }
  }

  @override
  bool shouldRepaint(_MoundPainter old) => old.highlight != highlight;
}

/// Avuç: içinde kar (eriyen) ya da su.
class _Palm extends StatelessWidget {
  const _Palm({required this.snow, required this.water});

  final double snow;
  final double water;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      height: 110,
      child: CustomPaint(painter: _PalmPainter(snow, water)),
    );
  }
}

class _PalmPainter extends CustomPainter {
  _PalmPainter(this.snow, this.water);

  final double snow;
  final double water;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cup = Path()
      ..moveTo(0, h * 0.35)
      ..quadraticBezierTo(w / 2, h * 1.15, w, h * 0.35)
      ..quadraticBezierTo(w / 2, h * 0.75, 0, h * 0.35)
      ..close();
    canvas.drawPath(cup, Paint()..color = const Color(0xFFC89B74));
    canvas.drawPath(
      cup,
      Paint()
        ..color = const Color(0xFF7A5236)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    if (water > 0) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w / 2, h * 0.56),
          width: w * 0.5 * water,
          height: h * 0.14 * water,
        ),
        Paint()..color = const Color(0xCC8EC6E0),
      );
    }
    if (snow > 0) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w / 2, h * 0.5 - 14 * snow),
          width: w * 0.55 * snow,
          height: h * 0.45 * snow,
        ),
        Paint()..color = const Color(0xFFF2F6F8),
      );
    }
  }

  @override
  bool shouldRepaint(_PalmPainter old) =>
      old.snow != snow || old.water != water;
}

class _BreathPainter extends CustomPainter {
  _BreathPainter(this.t, {required this.from, required this.to});

  final double t;
  final Offset from;
  final Offset to;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 7; i++) {
      final k = (t - i * 0.06).clamp(0.0, 1.0);
      if (k == 0) continue;
      final p =
          Offset.lerp(from, to, Curves.easeOut.transform(k))! +
          Offset(math.sin(k * 6 + i) * 18, 0);
      canvas.drawCircle(
        p,
        10 + 16 * k,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.35 * (1 - k))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
  }

  @override
  bool shouldRepaint(_BreathPainter old) => old.t != t;
}

class _RuneTile extends StatelessWidget {
  const _RuneTile({required this.rune, required this.glow});

  final String rune;
  final double glow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        color: const Color(0xDD120D09),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: KamColors.bronze, width: 2),
        boxShadow: [
          BoxShadow(
            color: KamColors.gold.withValues(alpha: 0.45 * glow),
            blurRadius: 18,
            spreadRadius: 2,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        rune,
        textDirection: TextDirection.rtl,
        style: TextStyle(
          fontFamily: KamFonts.runic,
          fontSize: 28,
          color: Color.lerp(KamColors.boneDim, KamColors.gold, glow),
        ),
      ),
    );
  }
}
