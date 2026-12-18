/// Çapraz savaş alanı: arka plan, kahraman kareleri, can çubukları,
/// mermiler ve uçan sayılar.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kam_engine/kam_engine.dart';

import '../../app/theme.dart';
import '../badges.dart';
import '../texts.dart';
import 'arena_fx.dart';
import 'speech.dart';
import 'sprites.dart';

const arenaBackground = 'assets/battle/arena.webp';

/// Geniş alanlar (katlanabilir açık, tablet yatay, küçük telefon) için
/// yatay arena görseli; yoksa dikey görsel kırpılarak kullanılır.
const arenaBackgroundWide = 'assets/battle/arena_wide.webp';

/// Alanın oranına göre arena görseli: en/boy 1,2'den genişse yatay olan.
String? arenaBackgroundFor(Size size) {
  final wide = size.width / math.max(1, size.height) > 1.2;
  if (wide && SpriteBank.hasAsset(arenaBackgroundWide)) {
    return arenaBackgroundWide;
  }
  if (SpriteBank.hasAsset(arenaBackground)) return arenaBackground;
  if (SpriteBank.hasAsset(arenaBackgroundWide)) return arenaBackgroundWide;
  return null;
}

/// Murat'ın seçim (altın) ve hedef (kırmızı) halkaları. Görsel içinde
/// elipsin merkezi ve yarıçapları (piksel) ölçüldü; arenadaki basık elipse
/// gerilerek çizilir.
class ArenaRings {
  static ui.Image? select;
  static ui.Image? target;
  static bool _started = false;

  static Future<void> load() async {
    if (_started) return;
    _started = true;
    Future<ui.Image?> one(String path) async {
      try {
        final data = await rootBundle.load(path);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        return (await codec.getNextFrame()).image;
      } catch (_) {
        return null;
      }
    }

    select = await one('assets/ui/ring_select.png');
    target = await one('assets/ui/ring_target.png');
  }
}

/// (merkez x, merkez y, yarıçap x, yarıçap y) görsel pikseli.
const _ringSelectGeo = (199.0, 151.0, 189.0, 113.0);
const _ringTargetGeo = (199.5, 153.0, 190.5, 106.0);

/// Bir 256 piksellik kare, alan genişliğinin bu oranı kadar çizilir.
const _frameToWidth = 0.4;

class ArenaView extends StatelessWidget {
  const ArenaView({
    super.key,
    required this.fx,
    required this.clock,
    required this.battle,
    required this.selectedId,
    this.targetId,
    required this.targetable,
    required this.ready,
    required this.onTap,
    required this.onLongPress,
    this.speech,
  });

  /// Kahraman sözü balonu (yoksa null).
  final Speech? speech;

  final ArenaFx fx;
  final ValueListenable<double> clock;
  final Battle battle;
  final String? selectedId;

  /// Onay bekleyen hedef (kırmızı halka).
  final String? targetId;

  /// Hedef seçilirken dokunulabilecek taraflar.
  final Set<Side> targetable;

  /// Bu sırada saldırabilecek kahramanlar.
  final Set<String> ready;
  final void Function(String id) onTap;
  final void Function(String id) onLongPress;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              switch (arenaBackgroundFor(size)) {
                final bg? => Image.asset(
                  bg,
                  fit: BoxFit.cover,
                  // Dizilişin ortası alanın %60'ında: görselin ortası oraya
                  // yakın düşsün.
                  alignment: const Alignment(0, 0.2),
                ),
                null => const CustomPaint(painter: _PlaceholderGround()),
              },
              ValueListenableBuilder<double>(
                valueListenable: clock,
                builder: (context, _, _) => _frame(size),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _frame(Size size) {
    final now = fx.now;
    final w = arenaUnit(size);
    final scale = w * _frameToWidth / SpriteSheet.renderSize;
    final geo = _Geo(fx, size, scale, now);
    final units = fx.units.values.toList()
      ..sort((a, b) => a.pos(now).dy.compareTo(b.pos(now).dy));
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _ArenaPainter(
              fx: fx,
              geo: geo,
              units: units,
              selectedId: selectedId,
              targetId: targetId,
              targetable: targetable,
              ready: ready,
            ),
          ),
        ),
        for (final u in units) ..._overlay(u, geo),
        ..._speechBubble(geo),
      ],
    );
  }

  /// Söz balonu: konuşan kahramanın başının üstünde, alana sığacak şekilde.
  List<Widget> _speechBubble(_Geo geo) {
    final sp = speech;
    if (sp == null) return const [];
    final age = geo.now - sp.shownAt;
    if (age < 0 || age > SpeechDirector.duration) return const [];
    final v = fx.units[sp.unitId];
    if (v == null) return const [];
    final a = geo.anchor(v);
    final head = geo.headHeight(v);
    final bw = math.min(geo.unit * 0.55, 240.0);
    final maxLeft = math.max(4.0, geo.size.width - bw - 4);
    final left = (a.dx - bw / 2).clamp(4.0, maxLeft).toDouble();
    final bottom = (geo.size.height - (a.dy - head - 34))
        .clamp(0.0, math.max(0.0, geo.size.height - 40))
        .toDouble();
    const fade = 0.25;
    final opacity = age < fade
        ? age / fade
        : (SpeechDirector.duration - age < fade
              ? (SpeechDirector.duration - age) / fade
              : 1.0);
    return [
      Positioned(
        left: left,
        bottom: bottom,
        width: bw,
        child: IgnorePointer(
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xF2EBDDC0),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: KamColors.bronze, width: 1.2),
                  boxShadow: const [
                    BoxShadow(color: Colors.black54, blurRadius: 6),
                  ],
                ),
                child: Text(
                  sp.text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.25,
                    fontStyle: FontStyle.italic,
                    color: KamColors.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  List<Widget> _overlay(ViewUnit v, _Geo geo) {
    final a = geo.anchor(v);
    final head = geo.headHeight(v);
    final w = geo.unit;
    final bw = w * 0.22;
    final real = battle.state.unitById(v.id);
    final ratio = v.maxHp == 0 ? 0.0 : (v.hp / v.maxHp).clamp(0.0, 1.0);
    final hpColor = ratio > 0.5
        ? const Color(0xFF6CC24A)
        : (ratio > 0.25 ? const Color(0xFFE39B2D) : const Color(0xFFD9442F));
    final opacity = v.opacity(geo.now);
    return [
      Positioned(
        left: a.dx - bw / 2,
        top: a.dy - head - 30,
        width: bw,
        child: IgnorePointer(
          child: Opacity(
            opacity: opacity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 13,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (real != null)
                        for (final st in real.statuses.take(3))
                          Icon(
                            switch (st.kind) {
                              StatusKind.attackBuff => Icons.arrow_upward,
                              StatusKind.damageReduction => Icons.shield,
                              StatusKind.rooted => Icons.grass,
                              StatusKind.taunt => Icons.campaign,
                              StatusKind.reflect => Icons.flip,
                              StatusKind.cover => Icons.security,
                              StatusKind.defenseBuff => Icons.shield_outlined,
                              StatusKind.poison => Icons.science,
                              StatusKind.confused => Icons.help_outline,
                              StatusKind.marked => Icons.gps_fixed,
                              StatusKind.untargetable => Icons.cloud,
                              StatusKind.empowered =>
                                Icons.keyboard_double_arrow_up,
                              StatusKind.deathWard => Icons.favorite_border,
                              StatusKind.curseAura => Icons.hourglass_bottom,
                              StatusKind.cursed => Icons.heart_broken,
                              StatusKind.shadowed => Icons.wb_twilight,
                              StatusKind.sureCrit => Icons.flare,
                              StatusKind.blinded => Icons.dark_mode,
                              StatusKind.counter => Icons.reply_all,
                              StatusKind.held => Icons.link,
                              StatusKind.lassoed => Icons.gesture,
                              StatusKind.defenseDown => Icons.broken_image,
                              StatusKind.regen => Icons.nightlight_round,
                            },
                            size: 11,
                            color: switch (st.kind) {
                              StatusKind.rooted => Colors.brown.shade200,
                              StatusKind.poison => Colors.lightGreenAccent,
                              _ => Colors.lightBlueAccent,
                            },
                            shadows: const [Shadow(blurRadius: 3)],
                          ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    if (real != null) ElementBadge(real.def.element, size: 15),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(color: Colors.black87, width: 0.8),
                        ),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: ratio,
                          child: Container(
                            decoration: BoxDecoration(
                              color: hpColor,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    if (real != null) RoleBadge(real.def.role, size: 15),
                  ],
                ),
                Text(
                  kamNum(v.hp),
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontSize: 9,
                    color: Colors.white70,
                    shadows: [Shadow(blurRadius: 3)],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      Positioned(
        left: a.dx - w * 0.1,
        top: a.dy - head,
        width: w * 0.2,
        height: head + w * 0.04,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onTap(v.id),
          onLongPress: () => onLongPress(v.id),
        ),
      ),
    ];
  }
}

/// Arena birimi: dizilişin (ve kahraman boylarının) ölçüldüğü uzunluk.
/// Telefonda alan genişliği; alan genişse (katlanabilir açık, tablet yatay)
/// yükseklikten türetilir ki diziliş ve başlar alana sığsın.
double arenaUnit(Size size) => math.min(size.width, size.height * 0.85);

/// Ekran geometrisi: arena oranından piksele.
class _Geo {
  _Geo(this.fx, this.size, this.scale, this.now);

  final ArenaFx fx;
  final Size size;
  final double scale;
  final double now;

  /// Sıraların ortası: alanın biraz altı (üstte can çubuklarına yer kalsın).
  Offset get center => Offset(size.width / 2, size.height * 0.6);

  /// Arenanın ölçü birimi: telefonda genişlik; katlanabilir/tablet gibi
  /// geniş ve kısa alanlarda yüksekliğe göre küçülür.
  double get unit => arenaUnit(size);

  Offset anchor(ViewUnit v) => center + v.pos(now) * unit;

  double headHeight(ViewUnit v) {
    final s = SpriteBank.get(v.heroId, v.tier, v.side);
    return s == null ? unit * 0.22 : s.ground.dy * scale * 0.95;
  }
}

class _ArenaPainter extends CustomPainter {
  _ArenaPainter({
    required this.fx,
    required this.geo,
    required this.units,
    required this.selectedId,
    this.targetId,
    required this.targetable,
    required this.ready,
  });

  final ArenaFx fx;
  final _Geo geo;
  final List<ViewUnit> units;
  final String? selectedId;

  /// Onay bekleyen hedef (kırmızı halka).
  final String? targetId;
  final Set<Side> targetable;
  final Set<String> ready;

  double get now => geo.now;

  @override
  void paint(Canvas canvas, Size size) {
    final w = geo.unit;
    for (final u in units) {
      _ring(canvas, u, w);
    }
    for (final u in units) {
      _unit(canvas, u, w);
    }
    for (final p in fx.projectiles) {
      _projectile(canvas, p, w);
    }
    for (final f in fx.floats) {
      _float(canvas, f, w);
    }
    for (final b in fx.banners) {
      _banner(canvas, b, size);
    }
  }

  void _ring(Canvas canvas, ViewUnit u, double w) {
    final a = geo.anchor(u);
    final o = u.opacity(now);
    final rect = Rect.fromCenter(center: a, width: w * 0.15, height: w * 0.055);
    canvas.drawOval(
      rect,
      Paint()..color = Colors.black.withValues(alpha: 0.35 * o),
    );
    final ringImg = u.id == targetId
        ? ArenaRings.target
        : (u.id == selectedId
              ? ArenaRings.select
              : (targetable.contains(u.side) ? ArenaRings.target : null));
    if (ringImg != null) {
      final g = ringImg == ArenaRings.target ? _ringTargetGeo : _ringSelectGeo;
      final rx = rect.width * 0.62;
      final ry = rect.height * 0.62;
      final sx = rx / g.$3;
      final sy = ry / g.$4;
      final dst = Rect.fromLTWH(
        a.dx - g.$1 * sx,
        a.dy - g.$2 * sy,
        ringImg.width * sx,
        ringImg.height * sy,
      );
      // Hedeflenebilir düşmanlar soluk ve nabız gibi; seçili/hedef tam.
      final strong = u.id == targetId || u.id == selectedId;
      final k = strong ? 1.0 : 0.35 + 0.25 * math.sin(now * 6);
      canvas.drawImageRect(
        ringImg,
        Rect.fromLTWH(0, 0, ringImg.width * 1.0, ringImg.height * 1.0),
        dst,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Colors.white.withValues(alpha: k * o),
      );
      return;
    }
    Color? c;
    var width = 1.5;
    if (u.id == targetId) {
      canvas.drawOval(
        rect.inflate(w * 0.012),
        Paint()
          ..color = const Color(0xFFE8472B).withValues(alpha: 0.35 * o)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      c = const Color(0xFFE8472B);
      width = 3.5;
    } else if (u.id == selectedId) {
      c = const Color(0xFFFFC94A);
      width = 3;
    } else if (targetable.contains(u.side)) {
      c = Color.lerp(
        const Color(0xFFFF5A4A),
        const Color(0xFFFFA08F),
        0.5 + 0.5 * math.sin(now * 6),
      );
      width = 2.5;
    } else if (ready.contains(u.id)) {
      c = const Color(0xFFF0C674).withValues(alpha: 0.55);
    } else {
      c = teamColor(u.team).withValues(alpha: 0.5);
    }
    canvas.drawOval(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = c!.withValues(alpha: c.a * o),
    );
  }

  void _unit(Canvas canvas, ViewUnit u, double w) {
    final a = geo.anchor(u);
    final o = u.opacity(now);
    if (o <= 0.01) return;
    final sheet = SpriteBank.get(u.heroId, u.tier, u.side);
    final sinceHit = now - u.hitT0;
    final glowK = u.glow == null || u.glowDur <= 0
        ? 0.0
        : (1 - (now - u.glowT0) / u.glowDur).clamp(0.0, 1.0);
    if (sheet != null) {
      final src = sheet.frameRect(u.frame(sheet, now));
      final dst = Rect.fromLTWH(
        a.dx - sheet.ground.dx * geo.scale,
        a.dy - sheet.ground.dy * geo.scale,
        sheet.fw * geo.scale,
        sheet.fh * geo.scale,
      );
      _draw(canvas, sheet.image, src, dst, o, sinceHit, u.glow, glowK);
      return;
    }
    // Karesi yok: kademe görseli, o da yoksa takım renginde daire.
    final shake = sinceHit < 0.3 ? math.sin(sinceHit * 60) * w * 0.012 : 0.0;
    final img = SpriteBank.portrait(u.heroId, u.tier);
    if (img != null) {
      final h = w * 0.22;
      final iw = h * img.width / img.height;
      final dst = Rect.fromLTWH(a.dx - iw / 2 + shake, a.dy - h, iw, h);
      final src = Rect.fromLTWH(
        0,
        0,
        img.width.toDouble(),
        img.height.toDouble(),
      );
      canvas.save();
      if (u.side == Side.b) {
        canvas.translate(dst.center.dx * 2, 0);
        canvas.scale(-1, 1);
      }
      _draw(canvas, img, src, dst, o, sinceHit, u.glow, glowK);
      canvas.restore();
      return;
    }
    final c = Offset(a.dx + shake, a.dy - w * 0.08);
    canvas.drawCircle(
      c,
      w * 0.07,
      Paint()..color = teamColor(u.team).withValues(alpha: 0.8 * o),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: u.heroId.characters.first.toUpperCase(),
        style: TextStyle(
          fontFamily: KamFonts.title,
          fontSize: w * 0.06,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  void _draw(
    Canvas canvas,
    ui.Image img,
    Rect src,
    Rect dst,
    double opacity,
    double sinceHit,
    Color? glow,
    double glowK,
  ) {
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Colors.white.withValues(alpha: opacity);
    canvas.drawImageRect(img, src, dst, paint);
    // Darbe anında kısa beyaz parlama.
    if (sinceHit < 0.16) {
      final k = 1 - sinceHit / 0.16;
      canvas.drawImageRect(
        img,
        src,
        dst,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = ColorFilter.mode(
            Colors.white.withValues(alpha: 0.75 * k * opacity),
            BlendMode.srcIn,
          ),
      );
    }
    if (glow != null && glowK > 0) {
      canvas.drawImageRect(
        img,
        src,
        dst,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = ColorFilter.mode(
            glow.withValues(alpha: 0.55 * glowK * opacity),
            BlendMode.srcIn,
          ),
      );
    }
  }

  void _projectile(Canvas canvas, Projectile p, double w) {
    final k = (now - p.t0) / p.dur;
    if (k < 0 || k > 1) return;
    final from = fx.units[p.fromId];
    final to = fx.units[p.toId];
    if (from == null || to == null) return;
    final start =
        geo.anchor(from) +
        (p.fromPx ?? Offset(0, -geo.headHeight(from) / geo.scale * 0.6)) *
            geo.scale;
    final end = geo.anchor(to) - Offset(0, geo.headHeight(to) * 0.45);
    // Taş kavisli uçar, ateş ve büyü dümdüz.
    Offset at(double t) {
      final p0 = Offset.lerp(start, end, t)!;
      return p.style == AttackStyle.rock
          ? p0 - Offset(0, math.sin(t * math.pi) * w * 0.12)
          : p0;
    }

    final (core, outer) = switch (p.style) {
      AttackStyle.fire => (const Color(0xFFFFF1A8), const Color(0xFFFF6A1A)),
      AttackStyle.magic => (const Color(0xFFE9D9FF), const Color(0xFF8B4DFF)),
      AttackStyle.rock => (const Color(0xFF9C8466), const Color(0xFF4A3A28)),
      AttackStyle.melee => (Colors.white, Colors.white),
    };
    final r = w * (p.style == AttackStyle.rock ? 0.022 : 0.026);
    for (var i = 4; i >= 1; i--) {
      final t = (k - i * 0.06).clamp(0.0, 1.0);
      canvas.drawCircle(
        at(t),
        r * (1 - i * 0.16),
        Paint()..color = outer.withValues(alpha: 0.18 * (5 - i)),
      );
    }
    final c = at(k);
    if (p.style != AttackStyle.rock) {
      canvas.drawCircle(
        c,
        r * 1.8,
        Paint()
          ..color = outer.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
    canvas.drawCircle(c, r, Paint()..color = outer);
    canvas.drawCircle(c, r * 0.55, Paint()..color = core);
  }

  void _float(Canvas canvas, FloatText f, double w) {
    final t = now - f.t0;
    if (t < 0 || t > FloatText.life) return;
    final u = fx.units[f.unitId];
    if (u == null) return;
    final a = geo.anchor(u);
    final head = geo.headHeight(u);
    final k = t / FloatText.life;
    final alpha = k < 0.7 ? 1.0 : 1 - (k - 0.7) / 0.3;
    final pop = t < 0.12 ? 0.7 + 2.5 * t : 1.0;
    final tp = TextPainter(
      text: TextSpan(
        text: f.text,
        style: TextStyle(
          fontFamily: KamFonts.title,
          fontSize: (f.big ? w * 0.065 : w * 0.05) * pop,
          fontWeight: FontWeight.w900,
          color: f.color.withValues(alpha: alpha),
          shadows: [
            Shadow(blurRadius: 4, color: Colors.black.withValues(alpha: alpha)),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final y = a.dy - head * 0.75 - k * w * 0.1;
    tp.paint(canvas, Offset(a.dx - tp.width / 2, y - tp.height / 2));
  }

  void _banner(Canvas canvas, FxBanner b, Size size) {
    final t = now - b.t0;
    if (t < 0 || t > FxBanner.life) return;
    final k = t / FxBanner.life;
    final alpha = k < 0.15
        ? k / 0.15
        : (k > 0.75 ? 1 - (k - 0.75) / 0.25 : 1.0);
    final w = arenaUnit(size);
    final tp = TextPainter(
      text: TextSpan(
        text: b.text,
        style: TextStyle(
          fontFamily: 'Cinzel',
          fontSize: w * 0.075,
          fontWeight: FontWeight.w900,
          color: b.color.withValues(alpha: alpha),
          shadows: [
            Shadow(blurRadius: 8, color: Colors.black.withValues(alpha: alpha)),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: w * 0.9);
    final c = Offset(size.width / 2, size.height * 0.48);
    canvas.drawRect(
      Rect.fromCenter(center: c, width: w, height: tp.height * 1.6),
      Paint()..color = Colors.black.withValues(alpha: 0.4 * alpha),
    );
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// Arena görseli gelene kadar: karanlık bozkırda yanık toprak bir meydan.
class _PlaceholderGround extends CustomPainter {
  const _PlaceholderGround();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A140F), Color(0xFF2E2418), Color(0xFF1C150F)],
        ).createShader(r),
    );
    final c = Offset(size.width * 0.5, size.height * 0.6);
    canvas.drawOval(
      Rect.fromCenter(
        center: c,
        width: size.width * 1.3,
        height: size.height * 0.85,
      ),
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                const Color(0xFF5A4630).withValues(alpha: 0.9),
                const Color(0xFF3A2C1E).withValues(alpha: 0.5),
                Colors.transparent,
              ],
              stops: const [0, 0.6, 1],
            ).createShader(
              Rect.fromCenter(
                center: c,
                width: size.width * 1.3,
                height: size.height * 0.85,
              ),
            ),
    );
    // Çapraz ızgara izi: yukarıdan bakışı hissettirir.
    final line = Paint()
      ..color = const Color(0xFFC8963E).withValues(alpha: 0.06)
      ..strokeWidth = 1;
    final step = size.width / 6;
    for (var i = -12; i < 12; i++) {
      final x = i * step;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height * 1.4, size.height),
        line,
      );
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height * 1.4, 0),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
