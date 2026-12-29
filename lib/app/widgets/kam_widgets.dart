import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sfx.dart';
import '../theme.dart';
import '../ui_assets.dart';
import 'glow_bar.dart';
import 'nine_slice.dart';

/// Yuvanın görseli pakette varsa onu, yoksa [fallback]'i gösterir.
class AssetOr extends StatelessWidget {
  const AssetOr(
    this.asset, {
    super.key,
    required this.fallback,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  final UiAsset asset;
  final Widget fallback;
  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    if (!UiAssets.instance.has(asset)) {
      return SizedBox(width: width, height: height, child: fallback);
    }
    if (asset.slice != null) {
      return SizedBox(
        width: width ?? double.infinity,
        height: height ?? double.infinity,
        child: NineSlice(asset),
      );
    }
    return Image(
      image: AssetImage(asset.path),
      fit: fit,
      width: width,
      height: height,
      gaplessPlayback: true,
      frameBuilder: (_, child, frame, sync) => sync
          ? child
          : AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: const Duration(milliseconds: 300),
              child: child,
            ),
      errorBuilder: (_, _, _) =>
          SizedBox(width: width, height: height, child: fallback),
    );
  }
}

/// Tam ekran arka plan: görsel yoksa koyu deri degrade + kilim deseni.
class KamBackdrop extends StatelessWidget {
  const KamBackdrop({super.key, required this.asset, this.glow});

  final UiAsset asset;

  /// Yer tutucuda köz ışığının yeri (ör. ocak, ruh kurdu).
  final Alignment? glow;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        AssetOr(
          asset,
          fallback: CustomPaint(
            painter: _BackdropPainter(glow ?? Alignment.center),
          ),
        ),
        // Üst ve alt kararma: arayüz öğeleri okunsun.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xCC0A0705),
                Color(0x000A0705),
                Color(0x000A0705),
                Color(0xE60A0705),
              ],
              stops: [0, 0.22, 0.65, 1],
            ),
          ),
        ),
      ],
    );
  }
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.glow);

  final Alignment glow;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF241911), KamColors.leather, KamColors.leatherDeep],
        ).createShader(rect),
    );
    // Silik baklava deseni.
    final motif = Paint()
      ..color = KamColors.bronze.withValues(alpha: 0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    const step = 56.0;
    for (var y = -step; y < size.height + step; y += step) {
      final shift = ((y / step).round().isEven) ? 0.0 : step / 2;
      for (var x = -step; x < size.width + step; x += step) {
        _diamond(canvas, Offset(x + shift, y), step * 0.32, motif);
      }
    }
    // Köz ışığı.
    final c = glow.alongSize(size);
    canvas.drawCircle(
      c,
      size.shortestSide * 0.9,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                KamColors.ember.withValues(alpha: 0.28),
                KamColors.ember.withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCircle(center: c, radius: size.shortestSide * 0.9),
            ),
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.glow != glow;
}

void _diamond(Canvas canvas, Offset c, double r, Paint paint) {
  final path = Path()
    ..moveTo(c.dx, c.dy - r)
    ..lineTo(c.dx + r, c.dy)
    ..lineTo(c.dx, c.dy + r)
    ..lineTo(c.dx - r, c.dy)
    ..close();
  canvas.drawPath(path, paint);
}

/// Kırmızı-siyah-okra kilim şeridi (yer tutucu; ileride döşenebilir görsel).
class KilimBand extends StatelessWidget {
  const KilimBand({super.key, this.height = 14});

  final double height;

  @override
  Widget build(BuildContext context) {
    if (UiAssets.instance.has(UiAsset.kilimBand)) {
      return SizedBox(
        height: height,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: AssetImage(UiAsset.kilimBand.path),
              repeat: ImageRepeat.repeatX,
              fit: BoxFit.fitHeight,
              alignment: Alignment.centerLeft,
            ),
          ),
        ),
      );
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _KilimPainter()),
    );
  }
}

class _KilimPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF140D0A),
    );
    final edge = Paint()..color = KamColors.ochre;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, h * 0.12), edge);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.88, size.width, h * 0.12), edge);
    final red = Paint()..color = KamColors.kilimRed;
    final ochre = Paint()..color = KamColors.ochre;
    final r = h * 0.34;
    var i = 0;
    for (var x = r; x < size.width + r; x += r * 2.2, i++) {
      _diamond(canvas, Offset(x, h / 2), r, red);
      _diamond(
        canvas,
        Offset(x, h / 2),
        r * 0.42,
        i.isEven ? ochre : Paint()
          ..color = const Color(0xFF140D0A),
      );
    }
  }

  @override
  bool shouldRepaint(_KilimPainter oldDelegate) => false;
}

/// Orhun yazısı şeridi. Kodla yazılır ki gerçek kelimeler olsun.
/// Şimdilik "Türk" ve "Tengri" sözcükleri; metin tasarımda kesinleşecek.
class OrhunStrip extends StatelessWidget {
  const OrhunStrip({
    super.key,
    this.size = 16,
    this.opacity = 0.7,
    this.color = KamColors.gold,
  });

  static const text = '𐱅𐰇𐰼𐰰 : 𐱅𐰭𐰼𐰃 : 𐱅𐰇𐰼𐰰 : 𐱅𐰭𐰼𐰃 : 𐱅𐰇𐰼𐰰';

  final double size;
  final double opacity;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.clip,
    textAlign: TextAlign.center,
    textDirection: TextDirection.rtl,
    style: TextStyle(
      fontFamily: KamFonts.runic,
      fontSize: size,
      letterSpacing: 3,
      color: color.withValues(alpha: opacity),
    ),
  );
}

/// Bronz perçinli deri panel, üstte kilim şeridi (Murat'ın savaş paneli,
/// 17 Ara'dan beri tüm paneller). Görsel yoksa kodla çizilir.
class KamPanel extends StatelessWidget {
  const KamPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (UiAssets.instance.has(UiAsset.battlePanel)) {
      return NineSlice(
        UiAsset.battlePanel,
        // Bronz kenar ~22 nokta, üstte kilim şeridi ~26 nokta.
        child: Padding(
          padding: padding.add(const EdgeInsets.fromLTRB(6, 16, 6, 6)),
          child: child,
        ),
      );
    }
    return CustomPaint(
      foregroundPainter: _PanelStudsPainter(),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [KamColors.leatherLight, Color(0xFF20170F)],
          ),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: KamColors.bronze, width: 2.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x99000000),
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class _PanelStudsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = KamColors.gold;
    final ring = Paint()
      ..color = KamColors.bronzeDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final c in [
      const Offset(0, 0),
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ]) {
      _diamond(canvas, c, 7, fill);
      _diamond(canvas, c, 7, ring);
    }
  }

  @override
  bool shouldRepaint(_PanelStudsPainter oldDelegate) => false;
}

enum KamButtonKind { primary, secondary }

/// Köz (ana) ya da yeşil (ikincil) buton. Etiket her zaman kodla yazılır.
class KamButton extends StatefulWidget {
  const KamButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = KamButtonKind.primary,
    this.icon,
    this.asset,
    this.trailing,
    this.semanticLabel,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final KamButtonKind kind;
  final IconData? icon;

  /// Temalı simge görseli; pakette varsa [icon] yerine çizilir.
  final UiAsset? asset;

  /// Yazının sağında duran ek (ör. düğmenin kazandıracağı ödül).
  final Widget? trailing;

  /// Ekran okuyucunun okuduğu metin; verilmezse [label].
  final String? semanticLabel;
  final bool busy;

  @override
  State<KamButton> createState() => _KamButtonState();
}

class _KamButtonState extends State<KamButton> {
  bool _down = false;

  bool get _enabled => widget.onPressed != null && !widget.busy;

  UiAsset get _asset {
    if (!_enabled) return UiAsset.buttonPrimaryDisabled;
    // İkincil buton da aynı oymalı bronz çerçeveyi kullanır (Murat 20 Ara:
    // yeşil ve dokusuz buton yok); farkı [_secondaryTone] ile koyu deri ton.
    return _down ? UiAsset.buttonPrimaryPressed : UiAsset.buttonPrimary;
  }

  Widget _tone(Widget child) =>
      widget.kind == KamButtonKind.secondary && _enabled
      ? ColorFiltered(colorFilter: _secondaryTone, child: child)
      : child;

  @override
  Widget build(BuildContext context) {
    final (light, dark) = switch (widget.kind) {
      KamButtonKind.primary => (KamColors.ember, KamColors.emberDark),
      KamButtonKind.secondary => (
        KamColors.leatherLight,
        KamColors.leatherDeep,
      ),
    };
    final colors = !_enabled
        ? [const Color(0xFF5E5448), const Color(0xFF3A332B)]
        : _down
        ? [dark, dark]
        : [light, dark];
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.busy)
          const Padding(
            padding: EdgeInsets.only(right: 10),
            child: SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: KamColors.bone,
              ),
            ),
          )
        else if (widget.asset != null && UiAssets.instance.has(widget.asset!))
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SlotIcon(
              widget.asset!,
              widget.icon ?? Icons.circle,
              size: 26,
            ),
          )
        else if (widget.icon != null)
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Icon(widget.icon, size: 20, color: KamColors.bone),
          ),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              kamUpper(context, widget.label),
              maxLines: 1,
              style: TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 15,
                letterSpacing: 1.5,
                color: _enabled ? KamColors.bone : KamColors.boneDim,
              ),
            ),
          ),
        ),
        if (widget.trailing case final trailing?)
          Padding(padding: const EdgeInsets.only(left: 10), child: trailing),
      ],
    );
    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.semanticLabel ?? widget.label,
      child: GestureDetector(
        onTapDown: _enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: _enabled
            ? () {
                Sfx.instance.play(SfxSound.tiklama);
                widget.onPressed!();
              }
            : null,
        child: SizedBox(
          height: 56,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _tone(
                AssetOr(
                  _asset,
                  fallback: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: colors,
                      ),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: KamColors.gold, width: 1.5),
                    ),
                  ),
                ),
              ),
              Padding(
                // Görselli butonda uçlardaki bronz başlıklara binmesin.
                padding: EdgeInsets.symmetric(
                  horizontal: UiAssets.instance.has(_asset) ? 40 : 20,
                ),
                child: Center(child: label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// İkincil butonun tonu: köz turuncusu iç deri yarı soluk ve koyu; çerçeve
/// yine bronz okunur.
const _secondaryTone = ColorFilter.matrix([
  0.70, 0.22, 0.04, 0, 0, //
  0.34, 0.42, 0.04, 0, 0, //
  0.16, 0.18, 0.18, 0, 0, //
  0, 0, 0, 1, 0,
]);

/// Bronz halkalı yuvarlak avatar. [portrait] (seçili profil resmi) yoksa
/// varsayılan avatar, o da yoksa adın baş harfi.
class KamAvatar extends StatelessWidget {
  const KamAvatar({
    super.key,
    required this.name,
    this.size = 52,
    this.portrait,
    this.crop = (0.5, 0.5, 1.0),
    this.portraitAspect = 1.0,
    this.background,
    this.frame,
  });

  final String name;
  final double size;

  /// Seçili çerçevenin yolu; null ise oyunun bronz çerçevesi. Bu görsellerin
  /// deliği enin %53'ü, süsleri [size]'ın biraz dışına taşar.
  final String? frame;

  /// Seçili profil resminin paketteki yolu (kahraman portresi).
  final String? portrait;

  /// Portrede dairede gösterilecek kare (merkez x, merkez y, kenar /
  /// genişlik).
  final (double, double, double) crop;
  final double portraitAspect;

  /// Portrenin arkasındaki zemin görselinin yolu (kahramanın takımı ya da
  /// hikaye sahnesi).
  final String? background;

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty
        ? '?'
        : kamUpper(context, name.characters.first);
    final framed = UiAssets.instance.has(UiAsset.avatarFrame);
    // Geçici çerçevede portre çapı çerçevenin %70'i.
    final inner = framed ? size * 0.7 : size;
    final face = ClipOval(
      child: SizedBox.square(
        dimension: inner,
        child: portrait != null
            ? _PortraitFace(
                portrait!,
                size: inner,
                crop: crop,
                aspect: portraitAspect,
                background: background,
              )
            : AssetOr(
                UiAsset.avatarDefault,
                fallback: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: RadialGradient(
                      colors: [Color(0xFF3B2A1C), KamColors.leatherDeep],
                    ),
                  ),
                  child: Center(
                    child: Text(
                      initial,
                      style: TextStyle(
                        fontFamily: KamFonts.title,
                        fontWeight: FontWeight.w700,
                        fontSize: inner * 0.45,
                        color: KamColors.gold,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          face,
          if (frame case final frame?)
            Positioned(
              left: -size * 0.13,
              top: -size * 0.13,
              width: size * 1.26,
              height: size * 1.26,
              child: Image.asset(frame),
            )
          else if (framed)
            Image.asset(UiAsset.avatarFrame.path, width: size, height: size)
          else
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: KamColors.bronze, width: size * 0.06),
              ),
            ),
        ],
      ),
    );
  }
}

/// Avatar içindeki kahraman portresi: arkada takımın zemin görseli,
/// önde portre; [crop] karesi (merkez x, merkez y, kenar; portreye oranla)
/// daireyi doldurur, yüz ortada durur.
class _PortraitFace extends StatelessWidget {
  const _PortraitFace(
    this.path, {
    required this.size,
    required this.crop,
    required this.aspect,
    this.background,
  });

  final String path;
  final double size;
  final (double, double, double) crop;

  /// Portrenin yükseklik / genişlik oranı.
  final double aspect;
  final String? background;

  @override
  Widget build(BuildContext context) {
    final (cx, cy, side) = crop;
    final w = size / side;
    final h = w * aspect;
    final bg = background;
    const fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [Color(0xFF3B2A1C), KamColors.leatherDeep],
        ),
      ),
    );
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned.fill(
          child: bg != null
              ? Image.asset(
                  bg,
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.15),
                  cacheWidth: 360,
                  color: const Color(0x33000000),
                  colorBlendMode: BlendMode.darken,
                  errorBuilder: (_, _, _) => fallback,
                )
              : fallback,
        ),
        Positioned(
          left: size / 2 - cx * w,
          top: size / 2 - cy * h,
          width: w,
          height: h,
          child: Image.asset(
            path,
            fit: BoxFit.fill,
            cacheWidth: (w * 3).round().clamp(96, 360),
            filterQuality: FilterQuality.medium,
          ),
        ),
      ],
    );
  }
}

/// İkon yuvası: görsel yoksa Material ikonu.
class SlotIcon extends StatelessWidget {
  const SlotIcon(
    this.asset,
    this.fallback, {
    super.key,
    this.size = 24,
    this.color,
  });

  final UiAsset asset;
  final IconData fallback;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => AssetOr(
    asset,
    width: size,
    height: size,
    fit: BoxFit.contain,
    fallback: Icon(fallback, size: size, color: color ?? KamColors.gold),
  );
}

/// Bölüm başlığı: altın serif yazı, iki yanda ince bronz çizgi ve baklava.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    Widget line() => Expanded(
      child: Container(
        height: 1.2,
        color: KamColors.bronze.withValues(alpha: 0.6),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: LayoutBuilder(
        builder: (context, box) {
          // İki baklava (22) ve iki kısa çizgi için yer bırak.
          final maxText = (box.maxWidth - 80).clamp(40.0, double.infinity);
          return Row(
            children: [
              line(),
              Transform.rotate(
                angle: math.pi / 4,
                child: Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  color: KamColors.gold,
                ),
              ),
              // Dar ekranda büyük yazıyla taşmasın: sığmazsa küçülür.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxText),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    kamUpper(context, text),
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      letterSpacing: 2,
                      color: KamColors.gold,
                    ),
                  ),
                ),
              ),
              Transform.rotate(
                angle: math.pi / 4,
                child: Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  color: KamColors.gold,
                ),
              ),
              line(),
            ],
          );
        },
      ),
    );
  }
}

/// Kare bronz ikon butonu (2.10): ayarlar, düzenle, kabul vb. Basılıyken
/// basık çerçeve görseli ve hafif küçülme. Geri ve kapat için
/// [KamBackButton] ve [KamCloseButton] kullan.
class KamIconButton extends StatefulWidget {
  const KamIconButton({
    super.key,
    required this.asset,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 40,
  });

  final UiAsset asset;
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double size;

  @override
  State<KamIconButton> createState() => _KamIconButtonState();
}

class _KamIconButtonState extends State<KamIconButton> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final frame = _down && UiAssets.instance.has(UiAsset.buttonIconPressed)
        ? UiAsset.buttonIconPressed
        : UiAsset.buttonIcon;
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        label: widget.tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _set(true),
          onTapCancel: () => _set(false),
          onTapUp: (_) => _set(false),
          onTap: () {
            Sfx.instance.play(SfxSound.tiklama);
            widget.onPressed();
          },
          child: AnimatedScale(
            scale: _down ? 0.92 : 1,
            duration: const Duration(milliseconds: 80),
            child: SizedBox.square(
              dimension: size,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AssetOr(
                    frame,
                    fit: BoxFit.contain,
                    fallback: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xCC120D09),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: KamColors.bronze, width: 1.5),
                      ),
                    ),
                  ),
                  Center(
                    child: SlotIcon(
                      widget.asset,
                      widget.icon,
                      size: size * 0.55,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Uygulamanın tek geri düğmesi: bronz çerçevede kabartma ok. Verilmezse
/// [onPressed] sayfayı kapatır (maybePop). AppBar'ın kendiliğinden koyduğu
/// geri oku da temada bu görsele bağlıdır ([kamActionIconTheme]).
class KamBackButton extends StatelessWidget {
  const KamBackButton({super.key, this.onPressed, this.size = 40});

  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => KamIconButton(
    asset: UiAsset.iconBack,
    icon: Icons.arrow_back,
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    size: size,
    onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
  );
}

/// Uygulamanın tek kapat/reddet düğmesi: bronz çerçevede kabartma çarpı.
/// Verilmezse [onPressed] sayfayı kapatır (maybePop).
class KamCloseButton extends StatelessWidget {
  const KamCloseButton({
    super.key,
    this.onPressed,
    this.size = 40,
    this.tooltip,
  });

  final VoidCallback? onPressed;
  final double size;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => KamIconButton(
    asset: UiAsset.iconClose,
    icon: Icons.close,
    tooltip: tooltip ?? MaterialLocalizations.of(context).closeButtonTooltip,
    size: size,
    onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
  );
}

/// AppBar'ın kendi koyduğu geri/kapat simgeleri de temalı olsun diye
/// (yeni bir ekran `leading` vermeyi unutursa bile).
ActionIconThemeData kamActionIconTheme() => ActionIconThemeData(
  backButtonIconBuilder: (context) =>
      const SlotIcon(UiAsset.iconBack, Icons.arrow_back, size: 26),
  closeButtonIconBuilder: (context) =>
      const SlotIcon(UiAsset.iconClose, Icons.close, size: 26),
);

/// Temalı çerçeveli düğme/kutu: Murat'ın Töz düğmesi (bronz perçinli deri,
/// 9-slice). Seçiliyken köz parıltılı, pasifken demir grisi. Filtre
/// sekmeleri, kademe seçici, sıralama ve stat kutuları bunu kullanır.
class KamFrame extends StatelessWidget {
  const KamFrame({
    super.key,
    required this.child,
    this.onTap,
    this.selected = false,
    this.enabled = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final bool enabled;
  final EdgeInsets padding;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final asset = !enabled
        ? UiAsset.tozButtonLocked
        : selected
        ? UiAsset.tozButtonGlow
        : UiAsset.tozButtonNormal;
    final content = Padding(padding: padding, child: child);
    final framed = UiAssets.instance.has(asset)
        ? NineSlice(asset, child: content)
        : DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF4A2A14) : KamColors.leatherDeep,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: selected ? KamColors.gold : KamColors.bronze,
                width: selected ? 2 : 1.5,
              ),
            ),
            child: content,
          );
    if (onTap == null) return framed;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: framed,
      ),
    );
  }
}

/// İnce temalı gösterge çubuğu (seviye, uyum, can): kararmış deri oluk,
/// bronz kenar, renginde parlayan dolgu ve üstte ışık çizgisi.
class KamMeter extends StatelessWidget {
  const KamMeter({
    super.key,
    required this.value,
    required this.color,
    this.height = 7,
  });

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(height / 2);
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: r,
        color: const Color(0xE6140C07),
        border: Border.all(color: KamColors.bronze, width: 1),
        boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 3)],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: value.clamp(0.0, 1.0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(color, Colors.white, 0.35)!,
                  color,
                  Color.lerp(color, Colors.black, 0.35)!,
                ],
                stops: const [0, 0.45, 1],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Temalı aç/kapa: Murat'ın Töz çerçevesi (KamFrame); açıkken köz
/// parıltılı ve altın yazı, kapalıyken sönük. Malzeme Switch'i yerine.
class KamToggle extends StatelessWidget {
  const KamToggle({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onLabel,
    required this.offLabel,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String onLabel;
  final String offLabel;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      label: semanticLabel,
      child: SizedBox(
        width: 104,
        height: 44,
        child: KamFrame(
          selected: value,
          enabled: onChanged != null,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          onTap: onChanged == null
              ? null
              : () {
                  Sfx.instance.play(SfxSound.tiklama);
                  onChanged!(!value);
                },
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                kamUpper(context, value ? onLabel : offLabel),
                maxLines: 1,
                style: TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  letterSpacing: 1.2,
                  color: value ? KamColors.gold : KamColors.boneDim,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Murat'ın kemik uçlu bronz çubuk çerçevesi (yükleme çubuğu) içinde
/// ışıltılı köz dolgusu. Seviye çubuğu ve kaydırıcı bunu kullanır.
class KamBar extends StatelessWidget {
  const KamBar({super.key, required this.value, this.height = 30});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final framed = UiAssets.instance.has(UiAsset.loadBar);
    if (!framed) {
      return KamMeter(
        value: value,
        color: KamColors.ember,
        height: height / 2.5,
      );
    }
    // Çerçevenin oyuğu (36 noktada): yanlarda 12,5, üstte 9, altta 12 nokta.
    final k = height / 36;
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const NineSlice(UiAsset.loadBar),
          Padding(
            padding: EdgeInsets.fromLTRB(13 * k, 9.5 * k, 13 * k, 12 * k),
            child: GlowFill(value: value, calm: true),
          ),
        ],
      ),
    );
  }
}

/// Bronz madalyon (açma düğmesi, kaydırıcı topuzu, mertebe yolu):
/// [child] yoksa ortasında kilim kırmızısı baklava. [lit] ise altın,
/// değilse donuk bronz.
class KamMedallion extends StatelessWidget {
  const KamMedallion({
    super.key,
    required this.size,
    required this.lit,
    this.child,
  });

  final double size;
  final bool lit;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _MedallionPainter(lit, diamond: child == null),
        child: child == null ? null : Center(child: child),
      ),
    );
  }
}

class _MedallionPainter extends CustomPainter {
  _MedallionPainter(this.lit, {this.diamond = true});

  final bool lit;
  final bool diamond;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c.translate(0, 1.5),
      r,
      Paint()..color = const Color(0x99000000),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.4),
          colors: lit
              ? const [Color(0xFFFFE3A3), KamColors.gold, Color(0xFF7A5420)]
              : const [Color(0xFFC59A5E), KamColors.bronze, Color(0xFF3E2A12)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r * 0.72,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xAA3B2410),
    );
    if (!diamond) return;
    _diamond(
      canvas,
      c,
      r * 0.34,
      Paint()..color = lit ? KamColors.kilimRed : const Color(0xFF4A3320),
    );
  }

  @override
  bool shouldRepaint(_MedallionPainter old) =>
      old.lit != lit || old.diamond != diamond;
}

/// Temalı kaydırıcı (ses düzeyi): KamBar çubuğu, Kut küresi topuz.
/// [onChanged] sürüklerken, [onChangeEnd] bırakınca.
class KamSlider extends StatelessWidget {
  const KamSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.enabled = true,
    this.semanticLabel,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  final bool enabled;
  final String? semanticLabel;

  static const _knob = 34.0;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    void step(double d) {
      final n = (v + d).clamp(0.0, 1.0);
      onChanged(n);
      onChangeEnd?.call(n);
    }

    final knob = UiAssets.instance.has(UiAsset.kutOrb)
        ? Image.asset(
            UiAsset.kutOrb.path,
            width: _knob,
            height: _knob,
            cacheWidth: 128,
            filterQuality: FilterQuality.medium,
          )
        : KamMedallion(size: _knob - 6, lit: enabled);
    return Semantics(
      slider: true,
      enabled: enabled,
      label: semanticLabel,
      value: '${(v * 100).round()}%',
      increasedValue: '${((v + 0.1).clamp(0.0, 1.0) * 100).round()}%',
      decreasedValue: '${((v - 0.1).clamp(0.0, 1.0) * 100).round()}%',
      onIncrease: enabled ? () => step(0.1) : null,
      onDecrease: enabled ? () => step(-0.1) : null,
      child: LayoutBuilder(
        builder: (context, box) {
          final track = box.maxWidth - _knob;
          double at(Offset p) => ((p.dx - _knob / 2) / track).clamp(0.0, 1.0);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: enabled
                ? (e) {
                    onChanged(at(e.localPosition));
                    onChangeEnd?.call(at(e.localPosition));
                  }
                : null,
            onHorizontalDragUpdate: enabled
                ? (e) => onChanged(at(e.localPosition))
                : null,
            onHorizontalDragEnd: enabled
                ? (_) => onChangeEnd?.call(value)
                : null,
            child: Opacity(
              opacity: enabled ? 1 : 0.45,
              child: SizedBox(
                height: 44,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _knob / 2 - 6,
                      ),
                      child: KamBar(value: v, height: 26),
                    ),
                    Positioned(left: track * v, child: knob),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
