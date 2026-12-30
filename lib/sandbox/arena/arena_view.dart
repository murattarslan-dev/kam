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
import '../../app/heroes/hero_catalog.dart' show isBurn;
import '../status_info.dart';
import '../texts.dart';
import 'arena_fx.dart';
import '../battle_cues.dart';
import 'speech.dart';
import 'sprites.dart';
import 'stage/stage.dart';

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

    select = await one('assets/ui/ring_select.webp');
    target = await one('assets/ui/ring_target.webp');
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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        // Sarsıntıda kenarlar boş görünmesin diye arka plan biraz büyük.
        final background = Transform.scale(
          scale: 1.05,
          child: switch (arenaBackgroundFor(size)) {
            final bg? => Image.asset(
              bg,
              fit: BoxFit.cover,
              // Dizilişin ortası alanın %60'ında: görselin ortası oraya
              // yakın düşsün.
              alignment: const Alignment(0, 0.2),
            ),
            null => const CustomPaint(painter: _PlaceholderGround()),
          },
        );
        return ClipRect(
          child: ValueListenableBuilder<double>(
            valueListenable: clock,
            child: background,
            builder: (context, _, bg) {
              final now = fx.now;
              final flash = fx.flashAt(now);
              return Stack(
                fit: StackFit.expand,
                children: [
                  Transform.translate(
                    offset: fx.shakeOffset(now) * arenaUnit(size),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [bg!, _frame(size)],
                    ),
                  ),
                  if (flash != null)
                    IgnorePointer(
                      child: ColoredBox(
                        color: flash.$1.withValues(alpha: flash.$2),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _frame(Size size) {
    final now = fx.now;
    fx.prune();
    // Kalıcı etkilerin neon parıltısı (Murat 21 Ara).
    final auras = <String, Color>{};
    for (final v in fx.units.values) {
      if (v.fallen) continue;
      final real = battle.state.unitById(v.id);
      if (real == null) continue;
      final c = auraColor(real.statuses);
      if (c != null) auras[v.id] = c;
    }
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
              auras: auras,
            ),
          ),
        ),
        for (final u in units) ..._overlay(u, geo),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _TextPainter(fx, geo)),
          ),
        ),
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
    // Düşmüşün can çubuğu ve dokunma alanı yok.
    if (v.fallen) return const [];
    final a = geo.anchor(v);
    final head = geo.headHeight(v);
    final w = geo.unit;
    final bw = w * (v.boss ? 0.42 : 0.22);
    final real = battle.state.unitById(v.id);
    final ratio = v.maxHp == 0 ? 0.0 : (v.hp / v.maxHp).clamp(0.0, 1.0);
    final hpColor = ratio > 0.5
        ? const Color(0xFF6CC24A)
        : (ratio > 0.25 ? const Color(0xFFE39B2D) : const Color(0xFFD9442F));
    final opacity = v.opacity(geo.now);
    return [
      Positioned(
        left: (a.dx - bw / 2).clamp(
          2.0,
          math.max(2.0, geo.size.width - bw - 2),
        ),
        // Boss'un başı alanın üstüne taşabilir: çubuk alanda kalır.
        top: math.max(2.0, a.dy - head - 30),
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
                        for (final (icon, color) in [
                          for (final r in battle.activeRulesOf(real))
                            if (ruleOnArena(r.rule))
                              (ruleIcon(r.rule), ruleColor(r.rule)),
                          for (final st in real.statuses)
                            (
                              statusIcon(st.kind, source: st.source),
                              statusColor(st.kind, source: st.source),
                            ),
                        ].take(5))
                          Icon(
                            icon,
                            size: 11,
                            color: color,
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
                    // Çok dar arenada can çubuğuna yer kalsın.
                    if (real != null && bw >= 48) ...[
                      const SizedBox(width: 3),
                      RoleBadge(real.def.role, size: 15),
                    ],
                  ],
                ),
                // Zemin her renk olabilir (kar, ateş, parlama): sayı koyu
                // bir plakada durur.
                Container(
                  margin: const EdgeInsets.only(top: 1),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xB3000000),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    kamNum(v.hp),
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      height: 1.15,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      Positioned(
        left: a.dx - w * (v.boss ? 0.22 : 0.1),
        top: math.max(0.0, a.dy - head),
        width: w * (v.boss ? 0.44 : 0.2),
        height: math.min(head, a.dy) + w * 0.04,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onTap(v.id),
        ),
      ),
    ];
  }
}

/// Kalıcı etkinin neon rengi: en önemli etki seçilir (yanık > zehir > lanet >
/// yenilenme > güç > koruma > bağ); yoksa null.
Color? auraColor(List<Status> statuses) {
  bool has(Iterable<StatusKind> ks) => statuses.any((s) => ks.contains(s.kind));
  if (statuses.any((s) => isBurn(s.kind, s.source))) return FxColors.fire;
  if (has(const [StatusKind.poison])) return FxColors.poison;
  if (has(const [
    StatusKind.cursed,
    StatusKind.curseAura,
    StatusKind.blinded,
    StatusKind.confused,
    StatusKind.defenseDown,
  ])) {
    return FxColors.curse;
  }
  if (has(const [StatusKind.regen])) return FxColors.heal;
  if (has(const [
    StatusKind.empowered,
    StatusKind.attackBuff,
    StatusKind.sureCrit,
  ])) {
    return FxColors.power;
  }
  if (has(const [
    StatusKind.damageReduction,
    StatusKind.defenseBuff,
    StatusKind.cover,
    StatusKind.deathWard,
    StatusKind.reflect,
  ])) {
    return FxColors.shield;
  }
  if (has(const [StatusKind.rooted, StatusKind.held, StatusKind.lassoed])) {
    return const Color(0xFFD9B36A);
  }
  return null;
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

  /// Bir kare sayfasının ekran ölçeği (boss sayfası daha büyük çizilir).
  double sheetScale(SpriteSheet s) => scale * SpriteSheet.renderSize / s.render;

  double headHeight(ViewUnit v) {
    if (fx.stage.actor(v) case final a?) return a.headTop * unit;
    if (ArenaStage.handles(v)) return unit * 0.22;
    final s = SpriteBank.get(v.heroId, v.tier, v.side);
    if (s == null) return unit * (v.boss ? 0.6 : 0.22);
    return s.ground.dy * sheetScale(s) * 0.95;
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
    required this.auras,
  });

  /// Kahraman → kalıcı etki neon rengi.
  final Map<String, Color> auras;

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
    final stage = fx.stage..advance(units, now, auras: auras);
    if (stage.eclipse > 0.01) _eclipse(canvas, size, w);
    for (final u in units) {
      _ring(canvas, u, w);
    }
    for (final m in stage.marks) {
      _mark(canvas, m, w);
    }
    for (final u in units) {
      _unit(canvas, u, w);
    }
    stage.render(canvas, size, geo.center, w);
    for (final u in units) {
      _ambient(canvas, u, w);
    }
    for (final p in fx.particles) {
      _particle(canvas, p, w);
    }
    for (final p in fx.projectiles) {
      _projectile(canvas, p, w);
    }
  }

  /// Güneş tutulmuş gibi kararan alan; avın çevresinde tutulan güneşin ince
  /// altın halkası kalır. Dolunay'da alan geceye döner, halka çıkmaz.
  void _eclipse(Canvas canvas, Size size, double w) {
    final stage = fx.stage, k = stage.eclipse, by = stage.eclipsedBy;
    final moonlit = by?.spec.has('ay') ?? false;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = moonlit
            ? Color.fromRGBO(8, 14, 44, 0.72 * k)
            : Color.fromRGBO(9, 6, 24, 0.8 * k),
    );
    final prey = by?.strike?.foe;
    if (moonlit || prey == null) return;
    final r = w * (0.15 + 0.12 * (1 - k)) * 1.5;
    final at = geo.center + ArenaStage.project(prey.home) * (w / worldPerArena);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(1, math.sin(pitch))
      ..drawCircle(
        Offset.zero,
        r,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            Offset.zero,
            r,
            [
              for (final c in const [
                Color(0x00FFB347),
                Color(0xFFFFE9A8),
                Color(0x99FF9A3C),
                Color(0x33E0601F),
                Color(0x00C04010),
              ])
                c.withValues(alpha: c.a * k),
            ],
            const [0.533, 0.627, 0.673, 0.79, 1],
          ),
      )
      ..restore();
  }

  /// Kalkan kayanın yerde bıraktığı çukur ve altındaki gölge.
  void _mark(Canvas canvas, GroundMark m, double w) {
    final px = w / worldPerArena;
    final at = geo.center + ArenaStage.project(m.at) * px;
    void oval(double r, Color c, double blur) => canvas.drawOval(
      Rect.fromCenter(
        center: at,
        width: 2 * r * px,
        height: 2 * r * px * math.sin(pitch),
      ),
      Paint()
        ..color = c
        ..maskFilter = ui.MaskFilter.blur(BlurStyle.normal, blur * px),
    );
    oval(
      m.size * 1.15 * m.power,
      const Color(0xFF2A1D12).withValues(alpha: 0.55 * m.power),
      0.08,
    );
    oval(
      m.size / (1 + 0.3 * m.height),
      Colors.black.withValues(alpha: 0.4 * m.power / (1 + m.height)),
      0.05 + 0.05 * m.height,
    );
  }

  void _ring(Canvas canvas, ViewUnit u, double w) {
    final a = geo.anchor(u);
    final o = u.opacity(now);
    final rk = u.boss ? 2.6 : 1.0;
    final rect = Rect.fromCenter(
      center: a,
      width: w * 0.15 * rk,
      height: w * 0.055 * rk,
    );
    final model = fx.stage.actor(u);
    if (model != null) {
      final (at, k) = model.shadow;
      // Bedenin asıl gölgesi sahnede; bu, ayak altındaki yumuşak koyuluk.
      // Düşük kalitede asıl gölge çizilmez, leke büyüyüp yerini tutar.
      final wide = ArenaStage.quality.shadows ? 1.0 : 1.6;
      final c = geo.center + ArenaStage.project(at) * (w / worldPerArena);
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..scale(w * 0.1 * k * wide, w * 0.042 * k * wide)
        ..drawCircle(
          Offset.zero,
          1,
          Paint()
            ..shader = ui.Gradient.radial(Offset.zero, 1, [
              Colors.black.withValues(alpha: 0.5 * k.clamp(0.0, 1.0) * o),
              Colors.transparent,
            ]),
        )
        ..restore();
    } else {
      canvas.drawOval(
        rect,
        Paint()..color = Colors.black.withValues(alpha: 0.35 * o),
      );
    }
    // Düşmüşün halkası yok: hedef olamaz, seçilemez.
    if (u.fallen) return;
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
    final sinceHit = now - u.hitT0;
    final glowK = u.glow == null || u.glowDur <= 0
        ? 0.0
        : (1 - (now - u.glowT0) / u.glowDur).clamp(0.0, 1.0);
    // 3D savaşçı sahnede çizilir; modeli yüklenirken yalnız gölgesi görünür.
    if (ArenaStage.handles(u)) return;
    final sheet = SpriteBank.get(u.heroId, u.tier, u.side);
    if (sheet != null) {
      final src = sheet.frameRect(u.frame(sheet, now));
      final k = geo.sheetScale(sheet);
      final dst = Rect.fromLTWH(
        a.dx - sheet.ground.dx * k,
        a.dy - sheet.ground.dy * k,
        sheet.fw * k,
        sheet.fh * k,
      );
      _draw(canvas, (sheet.image, src, dst), o, u, glowK);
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
      if (u.side != arenaMe) {
        canvas.translate(dst.center.dx * 2, 0);
        canvas.scale(-1, 1);
      }
      _draw(canvas, (img, src, dst), o, u, glowK);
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
    (ui.Image, Rect, Rect) art,
    double opacity,
    ViewUnit u,
    double glowK,
  ) {
    void paintArt(Paint paint, {double grow = 0}) =>
        canvas.drawImageRect(art.$1, art.$2, art.$3.inflate(grow), paint);
    final sinceHit = now - u.hitT0;
    final glow = u.glow;
    // Yanan kahraman alev sönene dek turuncu neonla parlar.
    final aura = auras[u.id] ?? (now < u.burnUntil ? FxColors.fire : null);
    final w = geo.unit;
    // Kalıcı etki: gövdenin ardında nabız gibi atan bulanık neon.
    if (aura != null && !u.fallen) {
      final pulse = 0.45 + 0.2 * math.sin(now * 4 + u.phase * 3);
      final sigma = w * 0.012;
      paintArt(
        grow: w * 0.006,
        Paint()
          ..filterQuality = FilterQuality.low
          ..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
          ..colorFilter = ColorFilter.mode(
            aura.withValues(alpha: pulse * opacity),
            BlendMode.srcIn,
          ),
      );
    }
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Colors.white.withValues(alpha: opacity);
    paintArt(paint);
    // Darbe: önce bembeyaz parlama, ardından darbe renginde iki kez yanıp
    // sönme.
    double tint = 0;
    var tintColor = Colors.white;
    if (sinceHit >= 0 && sinceHit < 0.08) {
      tint = 0.9;
    } else if (sinceHit >= 0.08 && sinceHit < 0.4) {
      final on = ((sinceHit - 0.08) / 0.08).floor().isEven;
      tint = on ? 0.6 * (1 - (sinceHit - 0.08) / 0.32) : 0;
      tintColor = u.hitColor;
    }
    // Canı çok azalan kahraman kırmızı nabız atar.
    if (tint == 0 && !u.fallen && u.maxHp > 0 && u.hp / u.maxHp < 0.25) {
      tint = 0.12 + 0.12 * math.sin(now * 7);
      tintColor = const Color(0xFFFF2A1A);
    }
    if (tint > 0) {
      paintArt(
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = ColorFilter.mode(
            tintColor.withValues(alpha: tint * opacity),
            BlendMode.srcATop,
          ),
      );
    }
    if (glow != null && glowK > 0) {
      // Neon dış ışık + gövdeye hafif renk.
      final sigma = w * 0.014;
      paintArt(
        grow: w * 0.008,
        Paint()
          ..filterQuality = FilterQuality.low
          ..blendMode = BlendMode.plus
          ..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
          ..colorFilter = ColorFilter.mode(
            glow.withValues(alpha: 0.8 * glowK * opacity),
            BlendMode.srcIn,
          ),
      );
      paintArt(
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = ColorFilter.mode(
            glow.withValues(alpha: 0.4 * glowK * opacity),
            BlendMode.srcATop,
          ),
      );
    }
  }

  /// Etkiler sürdükçe kahramanın çevresinde dönen küçük efektler:
  /// zehirde kabarcık, yenilenmede yükselen ışık, yanmada alev dilleri.
  void _ambient(Canvas canvas, ViewUnit u, double w) {
    if (u.fallen) return;
    final o = u.opacity(now);
    if (o <= 0.05) return;
    final a = geo.anchor(u);
    final head = geo.headHeight(u);
    final aura = auras[u.id];
    // Yanık sürdükçe alev sönmez; ateşli vuruşta kısa süre kalır.
    final lit = aura == FxColors.fire;
    final burning = lit || now < u.burnUntil;
    if (aura == null && !burning) return;
    final seed = u.phase * 13;
    double rnd(int i, int k) {
      final x = math.sin(i * 12.9898 + k * 78.233 + seed) * 43758.5453;
      return x - x.floorToDouble();
    }

    if (aura == FxColors.poison || aura == FxColors.heal) {
      final c = aura!;
      final poison = c == FxColors.poison;
      for (var i = 0; i < 4; i++) {
        final cyc = (now / (poison ? 1.4 : 1.8) + i / 4) % 1.0;
        final n = (now / (poison ? 1.4 : 1.8) + i / 4).floor();
        final x = a.dx + (rnd(i, n) - 0.5) * w * 0.09;
        final y = a.dy - head * (0.15 + cyc * 0.8);
        final alpha = math.sin(cyc * math.pi) * 0.8 * o;
        final r = w * (poison ? 0.008 + cyc * 0.005 : 0.005);
        if (poison) {
          canvas.drawCircle(
            Offset(x, y),
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4
              ..color = c.withValues(alpha: alpha),
          );
          canvas.drawCircle(
            Offset(x, y),
            r,
            Paint()..color = c.withValues(alpha: alpha * 0.25),
          );
        } else {
          canvas.drawCircle(
            Offset(x, y),
            r * 2.4,
            Paint()
              ..blendMode = BlendMode.plus
              ..color = c.withValues(alpha: alpha * 0.4)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 1.5),
          );
          canvas.drawCircle(
            Offset(x, y),
            r * 0.7,
            Paint()..color = Colors.white.withValues(alpha: alpha),
          );
        }
      }
    }
    if (burning) {
      // Vuruşta gür; süren yanıkta gövdeyi örtmeyen küçük, seyrek diller.
      final flare = ((u.burnUntil - now) / 0.5).clamp(0.0, 1.0);
      final left = lit ? math.max(0.9, flare) : flare;
      final small = lit ? 0.55 + 0.45 * flare : 1.0;
      final wide = lit ? 0.15 - 0.05 * flare : 0.1;
      final tongues = lit ? 10 : 6;
      for (var i = 0; i < tongues; i++) {
        final cyc = (now / 0.55 + i / tongues) % 1.0;
        final n = (now / 0.55 + i / tongues).floor();
        final x = a.dx + (rnd(i, n) - 0.5) * w * wide;
        final y = a.dy - head * (0.1 + rnd(i + 7, n) * 0.5) - cyc * w * 0.06;
        final r = w * 0.02 * small * (1 - cyc * 0.7);
        final c = Color.lerp(
          const Color(0xFFFFF0A0),
          const Color(0xFFFF3A0A),
          cyc,
        )!;
        canvas.drawCircle(
          Offset(x, y),
          r * 1.8,
          Paint()
            ..blendMode = BlendMode.plus
            ..color = c.withValues(alpha: 0.75 * left * o * (1 - cyc))
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r),
        );
      }
    }
  }

  void _particle(Canvas canvas, FxParticle p, double w) {
    final t = now - p.t0;
    if (t < 0 || t > p.life) return;
    final k = t / p.life;
    final u = p.unitId == null ? null : fx.units[p.unitId];
    final ground = geo.center + p.base * w;
    final head = u == null ? w * 0.2 : geo.headHeight(u);
    var pos =
        Offset(ground.dx, ground.dy - head * p.lift) +
        (p.vel * t + Offset(0, 0.5 * p.gravity * t * t)) * w;
    final r = p.size * w;
    final fadeIn = t < 0.04 ? t / 0.04 : 1.0;
    switch (p.kind) {
      case PKind.spark:
        final alpha = (1 - k) * fadeIn;
        canvas.drawCircle(
          pos,
          r * 2.2,
          Paint()
            ..blendMode = BlendMode.plus
            ..color = p.color.withValues(alpha: 0.55 * alpha)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 1.4),
        );
        canvas.drawCircle(
          pos,
          r * (1 - k * 0.5),
          Paint()
            ..color = Color.lerp(
              Colors.white,
              p.color,
              k,
            )!.withValues(alpha: alpha),
        );
      case PKind.blood:
        // Yere değince yayvan leke olur ve söner.
        final floor = ground.dy + r;
        final landed = pos.dy >= floor && p.gravity > 0;
        if (landed) pos = Offset(pos.dx, floor);
        final alpha = (k < 0.7 ? 1.0 : 1 - (k - 0.7) / 0.3) * 0.85;
        final paint = Paint()..color = p.color.withValues(alpha: alpha);
        if (landed) {
          canvas.drawOval(
            Rect.fromCenter(center: pos, width: r * 2.6, height: r * 0.9),
            paint,
          );
        } else {
          canvas.drawCircle(pos, r, paint);
        }
      case PKind.flame:
        final c = Color.lerp(
          const Color(0xFFFFF0A0),
          k < 0.5 ? p.color : const Color(0xFF8A1A05),
          k < 0.5 ? k * 2 : (k - 0.5) * 2,
        )!;
        final rr = r * (1 - k * 0.6);
        canvas.drawCircle(
          pos,
          rr * 1.6,
          Paint()
            ..blendMode = BlendMode.plus
            ..color = c.withValues(alpha: 0.6 * (1 - k) * fadeIn)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, rr * 0.8),
        );
      case PKind.bubble:
        final alpha = math.sin(k * math.pi) * 0.9;
        final rr = r * (0.6 + k * 0.8);
        canvas.drawCircle(
          pos,
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = p.color.withValues(alpha: alpha),
        );
        canvas.drawCircle(
          pos,
          rr * 1.6,
          Paint()
            ..blendMode = BlendMode.plus
            ..color = p.color.withValues(alpha: alpha * 0.25)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, rr),
        );
      case PKind.dust:
        canvas.drawCircle(
          pos,
          r * (0.6 + k),
          Paint()
            ..color = p.color.withValues(alpha: 0.35 * (1 - k) * fadeIn)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.5),
        );
      case PKind.ring:
        final e = Curves.easeOut.transform(k);
        final rect = Rect.fromCenter(
          center: ground,
          width: r * (0.4 + e),
          height: r * (0.4 + e) * 0.36,
        );
        canvas.drawOval(
          rect,
          Paint()
            ..blendMode = BlendMode.plus
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6 * (1 - k) + 1
            ..color = p.color.withValues(alpha: 0.5 * (1 - k))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
        canvas.drawOval(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * (1 - k) + 0.5
            ..color = p.color.withValues(alpha: 0.9 * (1 - k)),
        );
      case PKind.pillar:
        final alpha = k < 0.15 ? k / 0.15 : 1 - (k - 0.15) / 0.85;
        final width = r * (1 - k * 0.4);
        final h = head * 1.6;
        final rect = Rect.fromLTWH(
          ground.dx - width / 2,
          ground.dy - h,
          width,
          h,
        );
        canvas.drawRect(
          rect,
          Paint()
            ..blendMode = BlendMode.plus
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 0.3)
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                p.color.withValues(alpha: 0.55 * alpha),
                p.color.withValues(alpha: 0.25 * alpha),
                p.color.withValues(alpha: 0),
              ],
            ).createShader(rect),
        );
    }
  }

  void _projectile(Canvas canvas, Projectile p, double w) {
    final k = (now - p.t0) / p.dur;
    if (k < 0 || k > 1) return;
    final from = fx.units[p.fromId];
    final to = fx.units[p.toId];
    if (from == null || to == null) return;
    final fs = SpriteBank.get(from.heroId, from.tier, from.side);
    final sk = fs == null ? geo.scale : geo.sheetScale(fs);
    final start =
        geo.anchor(from) +
        (p.fromPx ?? Offset(0, -geo.headHeight(from) / sk * 0.6)) * sk;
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

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// Uçan sayılar ve mucize adı: can çubuklarının ve kahramanların önünde.
class _TextPainter extends CustomPainter {
  _TextPainter(this.fx, this.geo);

  final ArenaFx fx;
  final _Geo geo;

  double get now => geo.now;

  @override
  void paint(Canvas canvas, Size size) {
    for (final f in fx.floats) {
      _float(canvas, f, size);
    }
    for (final b in fx.banners) {
      _banner(canvas, b, size);
    }
  }

  void _float(Canvas canvas, FloatText f, Size size) {
    final t = now - f.t0;
    if (t < 0 || t > FloatText.life) return;
    final u = fx.units[f.unitId];
    if (u == null) return;
    final w = geo.unit;
    final a = geo.anchor(u);
    final head = geo.headHeight(u);
    final alpha = f.opacity(now);
    final pop = t < 0.12 ? 0.7 + 2.5 * t : 1.0;
    final fontSize =
        (f.big
            ? w * 0.065
            : f.lane > 0
            ? w * 0.036
            : w * 0.05) *
        pop;
    TextPainter text(Paint paint) => TextPainter(
      text: TextSpan(
        text: f.text,
        style: TextStyle(
          fontFamily: KamFonts.title,
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          foreground: paint,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Zemin her renk olabilir: sayının çevresinde koyu kontur.
    final outline = text(
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = fontSize * 0.2
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.black.withValues(alpha: 0.85 * alpha),
    );
    final fill = text(Paint()..color = f.color.withValues(alpha: alpha));
    // Gövdenin önünde doğar, can çubuğunun altına dek yükselir.
    final rise = 0.045 * Curves.easeOut.transform(t / FloatText.life);
    final y = a.dy - head * 0.5 - (rise + floatLift(f, fx.floats, now)) * w;
    double fit(double v, double extent, double max) =>
        v.clamp(2.0, math.max(2.0, max - extent - 2)).toDouble();
    final at = Offset(
      fit(a.dx - fill.width / 2, fill.width, size.width),
      fit(y - fill.height / 2, fill.height, size.height),
    );
    outline.paint(canvas, at);
    fill.paint(canvas, at);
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

/// Bir kahramanın arenada kapladığı alan (can çubuğu dahil), arena
/// alanının koordinatlarında. Öğretici bu alanı aydınlatır.
Rect? arenaUnitBounds(ArenaFx fx, Size size, String id) {
  final v = fx.units[id];
  if (v == null) return null;
  final w = arenaUnit(size);
  final scale = w * _frameToWidth / SpriteSheet.renderSize;
  final geo = _Geo(fx, size, scale, fx.now);
  final a = geo.anchor(v);
  final head = geo.headHeight(v);
  return Rect.fromLTRB(
    a.dx - w * 0.12,
    a.dy - head - 32,
    a.dx + w * 0.12,
    a.dy + w * 0.05,
  );
}
