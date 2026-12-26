/// Savaş ekranı (A düzeni) parçaları: geçici, kodla çizilmiş şekiller.
///
/// Murat'ın Nano Banana görselleri gelince (alt panel, Töz/Saldır butonları,
/// Kut küresi, yedek yuvası, kart çerçeveleri...) bu sınıfların içi görselle
/// değiştirilir; ekran düzeni aynı kalır.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/theme.dart';
import '../app/ui_assets.dart';
import '../app/widgets/nine_slice.dart';
import '../app/heroes/hero_catalog.dart';
import 'arena/sprites.dart';
import 'badges.dart';
import 'texts.dart' show heroDisplayName;

abstract final class Hud {
  static const leather = Color(0xFF2B1B11);
  static const leatherDeep = Color(0xFF150D08);
  static const leatherMid = Color(0xFF22160E);
  static const bronze = Color(0xFF9A6A33);
  static const gold = Color(0xFFF0C872);
  static const ember = Color(0xFFE8702A);
  static const bone = Color(0xFFECDFC3);
  static const boneDim = Color(0xFFA8977A);
  static const red = Color(0xFFD9472B);
  static const green = Color(0xFF6CC24A);
  static const sky = Color(0xFF7FB3D5);

  static Color hpColor(double r) =>
      r > 0.5 ? green : (r > 0.25 ? const Color(0xFFE39B2D) : red);
}

/// Kahramanın kademe görseli yolu (yoksa null).
String? heroArt(Unit u) {
  final p = 'assets/ui/heroes/hero_${u.def.id}_${u.tier}.webp';
  return SpriteBank.hasAsset(p) ? p : null;
}

/// Kademe görselinin kart portresi (`portrait_<id>_<kademe>.webp`, Murat 19
/// Ara): yüz ortada, kenarlarda en az %10 boşluk, kart oyuğu oranında
/// (1:1,48). Yoksa null; o zaman eski odak/tam görsel yolu kullanılır.
String? heroPortrait(String art) {
  final p = art.replaceFirst('/hero_', '/portrait_');
  if (p == art) return null;
  return UiAssets.instance.hasPath(p) || SpriteBank.hasAsset(p) ? p : null;
}

String heroName(Unit u) => heroDisplayName(u.def.id);

/// Kahraman listesindeki gibi yakın portre odağı (Murat 17 Ara: savaşta
/// kutular ve kartlar yakın portre, tüm yaratık kahraman detayında). Odaklar
/// 1. kademe görseline göre ölçüldü; diğer kademelerde görselin tamamı.
CardFocus? heroFocus(Unit u) {
  if (u.tier != 1) return null;
  for (final h in heroCatalog) {
    if (h.id == u.def.id) return h.cardFocus;
  }
  return null;
}

/// Görseli [focus] noktasına yakınlaşarak çizer (Kahramanlar ekranındaki
/// kart mantığı); odak yoksa görselin tamamı alta oturur.
class FocusedArt extends StatelessWidget {
  const FocusedArt(this.art, {super.key, this.focus, this.cache = 400});

  final String art;
  final CardFocus? focus;
  final int cache;

  @override
  Widget build(BuildContext context) {
    if (heroPortrait(art) case final p?) {
      return Image.asset(
        p,
        fit: BoxFit.cover,
        cacheWidth: cache < 360 ? 360 : cache,
        filterQuality: FilterQuality.medium,
      );
    }
    final f = focus;
    if (f == null) {
      return Image.asset(
        art,
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        cacheHeight: cache,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final ih = box.maxHeight * f.height;
        final iw = ih * f.aspect;
        return ClipRect(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: box.maxWidth * 0.5 - iw * f.x,
                top: box.maxHeight * f.anchor - ih * f.y,
                width: iw,
                height: ih,
                child: Image.asset(art, cacheWidth: 600),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Pakette varsa arayüz görseli, yoksa null (kodla çizilen yer tutucu kalır).
Widget? uiImage(UiAsset a, {BoxFit fit = BoxFit.contain, int? cacheWidth}) {
  if (!UiAssets.instance.has(a)) return null;
  return Image.asset(
    a.path,
    fit: fit,
    cacheWidth: cacheWidth,
    filterQuality: FilterQuality.medium,
  );
}

/// Ortası şeffaf çerçeve görselinin içine kahraman yüzü: yüz [inset] oranında
/// içeriden başlar, çerçeve üstte durur.
class FramedFace extends StatelessWidget {
  const FramedFace(
    this.unit, {
    super.key,
    required this.frame,
    this.inset = 0.12,
    this.cache = 200,
    this.dim = false,
  });

  final Unit unit;
  final Widget frame;
  final double inset;
  final int cache;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final p = c.biggest.shortestSide * inset;
        Widget face = HeroFace(unit, cache: cache);
        if (dim) {
          face = ColorFiltered(colorFilter: _grey, child: face);
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: EdgeInsets.all(p),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(p * 0.4),
                child: face,
              ),
            ),
            frame,
          ],
        );
      },
    );
  }
}

const _grey = ColorFilter.matrix([
  0.2, 0.4, 0.1, 0, -20, //
  0.2, 0.4, 0.1, 0, -20, //
  0.2, 0.4, 0.1, 0, -20, //
  0, 0, 0, 1, 0,
]);

/// Kahraman görseli kutuya bütünüyle sığdırılır (kırpılmaz).
class HeroFace extends StatelessWidget {
  const HeroFace(this.unit, {super.key, this.cache = 200, this.padding = 2});

  final Unit unit;
  final int cache;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final art = heroArt(unit);
    if (art == null) {
      return Center(
        child: Text(
          heroName(unit).characters.first,
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.bold,
            color: Hud.bone,
            fontSize: 18,
          ),
        ),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        TeamBackdrop(unit.def.team),
        if (heroFocus(unit) != null || heroPortrait(art) != null)
          FocusedArt(art, focus: heroFocus(unit))
        else
          Padding(
            padding: EdgeInsets.all(padding),
            child: FocusedArt(art, cache: cache),
          ),
      ],
    );
  }
}

/// Takımın arka plan görseli (kahraman detayındakiyle aynı: Yer bozkır,
/// Gök dağ yamacı, Yeraltı Tamag mağarası); ritüel çemberine ortalanır.
class TeamBackdrop extends StatelessWidget {
  const TeamBackdrop(this.team, {super.key});

  final Team team;

  static UiAsset assetOf(Team t) => switch (t) {
    Team.yer => UiAsset.heroDetailBackground,
    Team.gok => UiAsset.heroDetailBackgroundGok,
    Team.yeralti => UiAsset.heroDetailBackgroundYeralti,
  };

  @override
  Widget build(BuildContext context) {
    final a = assetOf(team);
    if (!UiAssets.instance.has(a)) return const SizedBox.shrink();
    return Image.asset(
      a.path,
      fit: BoxFit.cover,
      alignment: const Alignment(0, -0.15),
      // Tüm kutular aynı çözünürlüğü kullanır: önbellekte tek kopya.
      cacheWidth: 360,
      color: const Color(0x33000000),
      colorBlendMode: BlendMode.darken,
    );
  }
}

/// İnce can çubuğu.
class HpBar extends StatelessWidget {
  const HpBar(this.ratio, {super.key, this.color, this.height = 7});

  final double ratio;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(height / 2),
        border: Border.all(color: Hud.bronze, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: ratio.clamp(0.0, 1.0),
        heightFactor: 1,
        child: ColoredBox(color: color ?? Hud.hpColor(ratio)),
      ),
    );
  }
}

/// Kut küresi: sayı ortada, havuz tavanına göre parlaklık.
class KutOrb extends StatelessWidget {
  const KutOrb(this.kut, {super.key, this.size = 48, this.onTap});

  final int kut;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fill = (kut / Rules.kutCap).clamp(0.0, 1.0);
    final art = uiImage(UiAsset.kutOrb, cacheWidth: 256);
    if (art != null) {
      return Semantics(
        label: 'Kut $kut',
        child: GestureDetector(
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Kut doldukça küre köz rengiyle parlar.
                Container(
                  width: size * 0.7,
                  height: size * 0.7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Hud.ember.withValues(alpha: 0.2 + 0.6 * fill),
                        blurRadius: 6 + 10 * fill,
                        spreadRadius: 1 + 3 * fill,
                      ),
                    ],
                  ),
                ),
                Positioned.fill(child: art),
                Text(
                  '$kut',
                  style: TextStyle(
                    fontFamily: 'Cinzel',
                    fontWeight: FontWeight.w900,
                    fontSize: size * 0.34,
                    color: const Color(0xFF3A2614),
                    shadows: const [
                      Shadow(color: Colors.white70, blurRadius: 4),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Semantics(
      label: 'Kut $kut',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              center: const Alignment(-0.2, -0.3),
              colors: [
                Color.lerp(
                  const Color(0xFF6B5A40),
                  const Color(0xFFFFE9A8),
                  fill,
                )!,
                Color.lerp(const Color(0xFF3B2A1A), Hud.ember, fill)!,
                const Color(0xFF3A1606),
              ],
              stops: const [0, 0.55, 1],
            ),
            border: Border.all(color: Hud.gold, width: 2),
            boxShadow: [
              BoxShadow(
                color: Hud.ember.withValues(alpha: 0.3 + 0.5 * fill),
                blurRadius: 12,
              ),
            ],
          ),
          child: Text(
            '$kut',
            style: TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w900,
              fontSize: size * 0.36,
              color: Hud.leather,
            ),
          ),
        ),
      ),
    );
  }
}

/// Yedek kahraman yuvası: hazır, dinleniyor (kalan sıra) ya da seçili.
class BenchSlot extends StatelessWidget {
  const BenchSlot({
    super.key,
    required this.unit,
    this.size = 44,
    this.highlight = false,
    this.resting,
    this.onTap,
  });

  final Unit unit;
  final double size;
  final bool highlight;

  /// Dinleniyorsa geri dönmesine kalan sıra.
  final int? resting;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final border = highlight ? Hud.gold : Hud.bronze;
    final frame = uiImage(
      resting != null
          ? UiAsset.benchSlotResting
          : (highlight ? UiAsset.benchSlotReady : UiAsset.benchSlotNormal),
      fit: BoxFit.fill,
      cacheWidth: 200,
    );
    if (frame != null) {
      return Tooltip(
        message: 'Yedek: ${heroName(unit)}',
        child: GestureDetector(
          onTap: onTap,
          child: SizedBox(
            width: size + 4,
            height: size + 4,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: FramedFace(
                    unit,
                    frame: frame,
                    inset: 0.13,
                    cache: 140,
                    dim: resting != null,
                  ),
                ),
                if (resting != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: Text(
                        '$resting',
                        style: const TextStyle(
                          fontFamily: 'Cinzel',
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Hud.bone,
                          shadows: [Shadow(blurRadius: 4)],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    Widget face = HeroFace(unit, cache: 140);
    if (resting != null) {
      face = ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          0.2, 0.4, 0.1, 0, -20, //
          0.2, 0.4, 0.1, 0, -20, //
          0.2, 0.4, 0.1, 0, -20, //
          0, 0, 0, 1, 0,
        ]),
        child: face,
      );
    }
    return Tooltip(
      message: 'Yedek: ${heroName(unit)}',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: size + 4,
          height: size + 4,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: Hud.leather,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: border, width: highlight ? 2.5 : 2),
                  boxShadow: highlight
                      ? const [BoxShadow(color: Hud.gold, blurRadius: 10)]
                      : null,
                ),
                clipBehavior: Clip.antiAlias,
                child: face,
              ),
              if (resting != null)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 16,
                    height: 16,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Color(0xFF9E2A1F),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$resting',
                      style: const TextStyle(
                        fontFamily: KamFonts.title,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Görselli düğmenin durumları (Murat'ın 4 durumlu Töz butonu gibi).
class HudFrames {
  const HudFrames({
    required this.normal,
    required this.pressed,
    required this.glow,
    required this.locked,
  });

  final UiAsset normal;
  final UiAsset pressed;
  final UiAsset glow;
  final UiAsset locked;

  static const toz = HudFrames(
    normal: UiAsset.tozButtonNormal,
    pressed: UiAsset.tozButtonPressed,
    glow: UiAsset.tozButtonGlow,
    locked: UiAsset.tozButtonLocked,
  );

  /// Saldır butonu: parıltılı durumu yok, normal kullanılır.
  static const attack = HudFrames(
    normal: UiAsset.attackNormal,
    pressed: UiAsset.attackPressed,
    glow: UiAsset.attackNormal,
    locked: UiAsset.attackDisabled,
  );

  bool get available => UiAssets.instance.has(normal);
}

/// Deri yüzlü, bronz çerçeveli düğme. [accent] çerçeve rengi; [glow] hazır
/// (yeterli Kut) durumunda altın parıltı. [frames] verilirse ve görseller
/// varsa 9-slice görselle çizilir (normal / basılı / parıltılı / kilitli).
class HudButton extends StatefulWidget {
  const HudButton({
    super.key,
    required this.onPressed,
    required this.title,
    this.subtitle,
    this.icon,
    this.accent = Hud.bronze,
    this.subtitleColor = Hud.gold,
    this.glow = false,
    this.fill,
    this.textColor = Hud.bone,
    this.height = 50,
    this.width,
    this.radius = 10,
    this.frames,
  });

  final VoidCallback? onPressed;
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color accent;
  final Color subtitleColor;
  final bool glow;
  final List<Color>? fill;
  final Color textColor;
  final double height;
  final double? width;
  final double radius;
  final HudFrames? frames;

  @override
  State<HudButton> createState() => _HudButtonState();
}

class _HudButtonState extends State<HudButton> {
  bool _down = false;

  Widget _content({required bool on}) {
    final w = widget;
    final text = on ? w.textColor : Hud.boneDim;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (w.icon != null)
            Icon(w.icon, size: 16, color: text)
          else
            // Uzun İngilizce sözler (Withdraw) kesilmesin, küçülsün.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                w.title,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: KamFonts.title,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: text,
                  shadows: const [Shadow(color: Colors.black, blurRadius: 3)],
                ),
              ),
            ),
          if (w.subtitle != null || w.icon != null)
            Text(
              w.icon != null ? w.title : w.subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: KamFonts.title,
                fontSize: 10,
                color: on ? w.subtitleColor : Hud.boneDim,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final on = w.onPressed != null;
    // Çerçeve verilmeyen düğmeler de Murat'ın Töz çerçevesini kullanır.
    final frames = w.frames ?? HudFrames.toz;
    if (frames.available) {
      final asset = !on
          ? frames.locked
          : (_down ? frames.pressed : (w.glow ? frames.glow : frames.normal));
      return Semantics(
        button: true,
        enabled: on,
        label: w.title,
        child: GestureDetector(
          onTapDown: on ? (_) => setState(() => _down = true) : null,
          onTapUp: on ? (_) => setState(() => _down = false) : null,
          onTapCancel: on ? () => setState(() => _down = false) : null,
          onTap: w.onPressed,
          child: SizedBox(
            width: w.width,
            height: w.height,
            child: NineSlice(
              asset,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: _content(on: on),
              ),
            ),
          ),
        ),
      );
    }
    return Opacity(
      opacity: on ? 1 : 0.45,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: w.onPressed,
          borderRadius: BorderRadius.circular(w.radius),
          child: Ink(
            width: w.width,
            height: w.height,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: w.fill ?? const [Color(0xFF3B2617), Hud.leatherMid],
              ),
              borderRadius: BorderRadius.circular(w.radius),
              border: Border.all(color: w.glow ? Hud.gold : w.accent, width: 2),
              boxShadow: w.glow && on
                  ? [
                      BoxShadow(
                        color: Hud.gold.withValues(alpha: 0.45),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
            child: _content(on: true),
          ),
        ),
      ),
    );
  }
}

/// Savaş alt paneli zemini: görsel varsa 9-slice, yoksa deri degrade.
class HudPanel extends StatelessWidget {
  const HudPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!UiAssets.instance.has(UiAsset.battlePanel)) {
      return Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Hud.leather, Hud.leatherDeep],
          ),
          border: Border(top: BorderSide(color: Hud.gold, width: 2)),
        ),
        child: child,
      );
    }
    return NineSlice(
      UiAsset.battlePanel,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 30, 14, 12),
        child: child,
      ),
    );
  }
}

/// 2D kart görünümü: üstte rakip, altta bizim sahamız (3 yuva).
class CardBoard extends StatelessWidget {
  const CardBoard({
    super.key,
    required this.state,
    required this.top,
    required this.selectedId,
    required this.targetId,
    required this.targetable,
    required this.ready,
    required this.onTap,
  });

  final BattleState state;

  /// Üst sırada duran taraf.
  final Side top;
  final String? selectedId;
  final String? targetId;
  final Set<Side> targetable;
  final Set<String> ready;
  final void Function(Unit u) onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(colors: [Hud.leather, Hud.leatherDeep]),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          // Üstte tur çubuğu (52), altta hedef şeridi (70) için yer kalır.
          final h = c.maxHeight - 52 - 70;
          final w = c.maxWidth;
          // Kart yüksekliği / genişliği (Murat'ın takım çerçeveleri 400×617).
          final ratio = _frameOf(Team.yer) != null ? 1.54 : 1.45;
          const divider = Text(
            '◆ ◇ ◆ ◇ ◆',
            style: TextStyle(
              fontFamily: KamFonts.title,
              color: Hud.bronze,
              letterSpacing: 6,
              fontSize: 11,
            ),
          );
          // Telefon: rakip üstte, biz altta, aralarında takımları ayıran
          // boşluk (alanın ~%15'i). Geniş ve kısa alanda (katlanabilir açık,
          // tablet yatay) iki takım yan yana: biz solda, rakip sağda.
          final gapV = math.max(24.0, h * 0.15);
          final stackedH = math
              .min((h - gapV) / 2, (w - 40) / 3 * ratio)
              .clamp(40.0, 180.0);
          final gapH = math.max(32.0, w * 0.06);
          final sideH = math
              .min(h - 8, (w - gapH - 60) / 6 * ratio)
              .clamp(40.0, 200.0);
          final sideBySide = sideH > stackedH * 1.15;
          final cardH = sideBySide ? sideH : stackedH;
          final cardW = cardH / ratio;
          final compact = cardH < 120;
          Widget row(Side side) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < Rules.fieldSlots; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: SizedBox(
                    width: cardW,
                    height: cardH,
                    child: _card(state.sideOf(side).atSlot(i), compact),
                  ),
                ),
            ],
          );
          if (sideBySide) {
            return Column(
              children: [
                const SizedBox(height: 52),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      row(top.other),
                      SizedBox(
                        width: gapH,
                        child: const Center(
                          child: RotatedBox(quarterTurns: 1, child: divider),
                        ),
                      ),
                      row(top),
                    ],
                  ),
                ),
                const SizedBox(height: 70),
              ],
            );
          }
          return Column(
            children: [
              const SizedBox(height: 52),
              row(top),
              // Takımlar arasında boşluk: ayraç ortada.
              const Expanded(child: Center(child: divider)),
              row(top.other),
              const SizedBox(height: 70),
            ],
          );
        },
      ),
    );
  }

  Widget _card(Unit? u, bool compact) {
    if (u == null) {
      // Boş yuva: sönük, renksiz kart çerçevesi.
      final frame = uiImage(UiAsset.cardFrameYer, fit: BoxFit.fill);
      if (frame != null) {
        return Opacity(
          opacity: 0.35,
          child: ColorFiltered(colorFilter: _grey, child: frame),
        );
      }
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Hud.bronze.withValues(alpha: 0.35)),
          color: Colors.black26,
        ),
      );
    }
    final Color border;
    var glow = false;
    if (u.id == targetId) {
      border = Hud.red;
      glow = true;
    } else if (u.id == selectedId) {
      border = Hud.gold;
      glow = true;
    } else if (targetable.contains(u.side)) {
      border = const Color(0xFFFF8A70);
    } else {
      // Takımı arka plan gösterir; çerçeve yalnız seçim/hedef için renklenir.
      border = Hud.bronze;
    }
    final ratio = u.maxHp == 0 ? 0.0 : u.hp / u.maxHp;
    final cds = u.tozCooldowns.where((c) => c > 0);
    if (_frameOf(u.def.team) case final frame?) {
      return _framedCard(u, frame, compact, ratio, cds, border, glow);
    }
    return GestureDetector(
      onTap: () => onTap(u),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: Hud.leather,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: border, width: 3),
                boxShadow: glow
                    ? [BoxShadow(color: border, blurRadius: 14)]
                    : null,
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  TeamBackdrop(u.def.team),
                  if (heroArt(u) case final art?)
                    Positioned(
                      left: 4,
                      right: 4,
                      top: 4,
                      bottom: compact ? 26 : 42,
                      child: Image.asset(
                        art,
                        fit: BoxFit.contain,
                        alignment: Alignment.bottomCenter,
                        cacheHeight: 360,
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        6,
                        compact ? 6 : 16,
                        6,
                        compact ? 3 : 5,
                      ),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x00150D08), Color(0xF0150D08)],
                          stops: [0, 0.4],
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            heroName(u).toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Cinzel',
                              fontWeight: FontWeight.w900,
                              fontSize: 10,
                              color: Hud.bone,
                            ),
                          ),
                          const SizedBox(height: 3),
                          HpBar(ratio, height: 6),
                          if (!compact) const SizedBox(height: 2),
                          if (!compact)
                            Text(
                              '${kamNum(u.hp)}/${kamNum(u.maxHp)}'
                              '${cds.isEmpty ? '' : '  ⏳${cds.reduce((a, b) => a < b ? a : b)}'}',
                              style: const TextStyle(
                                fontFamily: KamFonts.title,
                                fontSize: 9,
                                color: Hud.boneDim,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    left: 4,
                    child: ElementBadge(u.def.element, size: compact ? 16 : 20),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: RoleBadge(u.def.role, size: compact ? 16 : 20),
                  ),
                  if (u.statuses.isNotEmpty)
                    Positioned(
                      top: compact ? 22 : 28,
                      right: 6,
                      child: Icon(
                        Icons.auto_awesome,
                        size: 13,
                        color: Hud.gold.withValues(alpha: 0.9),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (ready.contains(u.id) && u.id != selectedId)
            const Positioned(
              top: -15,
              left: 0,
              right: 0,
              child: Center(
                child: Text(
                  '▼',
                  style: TextStyle(color: Hud.gold, fontSize: 12),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static UiAsset _frameAsset(Team t) => switch (t) {
    Team.yer => UiAsset.cardFrameYer,
    Team.gok => UiAsset.cardFrameGok,
    Team.yeralti => UiAsset.cardFrameYeralti,
  };

  static Widget? _frameOf(Team t) =>
      uiImage(_frameAsset(t), fit: BoxFit.fill, cacheWidth: 400);

  /// Murat'ın takım çerçeveli kartı (HeroFrameCard); seçim/hedef çerçeveyi
  /// değil dıştaki parıltıyı boyar.
  Widget _framedCard(
    Unit u,
    Widget frame,
    bool compact,
    double ratio,
    Iterable<int> cds,
    Color border,
    bool glow,
  ) {
    final marked = glow || border != Hud.bronze;
    return GestureDetector(
      onTap: () => onTap(u),
      child: HeroFrameCard(
        team: u.def.team,
        element: u.def.element,
        role: u.def.role,
        name: heroName(u),
        art: heroArt(u),
        focus: heroFocus(u),
        hpRatio: ratio,
        compact: compact,
        glowColor: marked ? border : null,
        strongGlow: glow,
        marker: ready.contains(u.id) && u.id != selectedId,
        status: u.statuses.isNotEmpty,
        cooldown: cds.isEmpty ? null : cds.reduce((a, b) => a < b ? a : b),
      ),
    );
  }
}

/// Takım çerçeveli kahraman kartı: savaşın kart görünümünde ve Kahramanlar
/// ekranında aynı tasarım (Murat 17 Ara). Görsel çerçevenin oyuğunda, ad (ve
/// varsa can) alttaki plakada, element/rol kilim rozetleri üst köşelerde.
class HeroFrameCard extends StatelessWidget {
  const HeroFrameCard({
    super.key,
    required this.team,
    required this.element,
    required this.role,
    required this.name,
    this.art,
    this.hpRatio,
    this.subtitle,
    this.compact = false,
    this.glowColor,
    this.strongGlow = false,
    this.marker = false,
    this.status = false,
    this.cooldown,
    this.placeholder,
    this.focus,
    this.veiled = false,
    this.locked = false,
  });

  /// Sahip olunmayan kahraman: kart gri ve soluk, plakadaki yazı tam parlak.
  final bool locked;

  /// Henüz tanınmayan kahraman: görsel karanlık siluet, rozetler gizli.
  final bool veiled;

  /// Yakın portre odağı (Kahramanlar ekranıyla aynı).
  final CardFocus? focus;

  final Team team;
  final HeroElement element;
  final Role role;
  final String name;
  final String? art;

  /// Savaşta can çubuğu; null ise gösterilmez.
  final double? hpRatio;

  /// Can yerine plakada ikinci satır (ör. rol adı).
  final String? subtitle;
  final bool compact;
  final Color? glowColor;
  final bool strongGlow;

  /// Saldırabilir kahramanın üstündeki ▼ işareti.
  final bool marker;
  final bool status;
  final int? cooldown;

  /// Görseli olmayan kahraman için yer tutucu.
  final Widget? placeholder;

  static UiAsset frameAsset(Team t) => switch (t) {
    Team.yer => UiAsset.cardFrameYer,
    Team.gok => UiAsset.cardFrameGok,
    Team.yeralti => UiAsset.cardFrameYeralti,
  };

  /// Çerçeve görselinin oranı (yükseklik / genişlik).
  static const ratio = 1.54;

  static bool get available => UiAssets.instance.has(UiAsset.cardFrameYer);

  /// Plakadaki yazı: Gök çerçevesinin plakası açık renk, orada koyu mürekkep.
  static Color plateInk(Team t, {bool locked = false}) =>
      t == Team.gok && !locked ? KamColors.ink : Hud.bone;

  static Widget _dim(Widget card) => Opacity(
    opacity: 0.55,
    child: ColorFiltered(
      colorFilter: const ColorFilter.matrix([
        0.33, 0.33, 0.33, 0, 0, //
        0.33, 0.33, 0.33, 0, 0, //
        0.33, 0.33, 0.33, 0, 0, //
        0, 0, 0, 1, 0, //
      ]),
      child: card,
    ),
  );

  Widget _veil(Widget art) => !veiled
      ? art
      : ColorFiltered(
          colorFilter: const ColorFilter.mode(
            Color(0xFF0B0806),
            BlendMode.srcIn,
          ),
          child: art,
        );

  @override
  Widget build(BuildContext context) {
    final ink = plateInk(team, locked: locked);
    // Gölge yalnız açık yazıda; koyu yazıyı bulanıklaştırır.
    final inkShadows = ink == Hud.bone
        ? const [Shadow(blurRadius: 3), Shadow(blurRadius: 2)]
        : null;
    final frame = uiImage(frameAsset(team), fit: BoxFit.fill, cacheWidth: 400);
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final h = c.maxHeight;
        final badge = compact ? 15.0 : 19.0;
        final glow = glowColor;
        final plate = Positioned(
          left: w * (hpRatio == null ? 0.165 : 0.15),
          right: w * (hpRatio == null ? 0.165 : 0.15),
          // Gök çerçevesinin plakası biraz aşağıda: ad kenara binmesin.
          top: h * (team == Team.gok ? 0.807 : 0.795),
          bottom: h * (team == Team.gok ? 0.083 : 0.095),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: hpRatio == null
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: hpRatio == null
                      ? Alignment.center
                      : Alignment.centerLeft,
                  child: Text(
                    name.toUpperCase(),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Cinzel',
                      fontWeight: FontWeight.w900,
                      fontSize: compact ? 11 : 14,
                      height: 1.05,
                      color: ink,
                      shadows: inkShadows,
                    ),
                  ),
                ),
              ),
              if (hpRatio case final r?) ...[
                SizedBox(height: compact ? 2 : 3),
                HpBar(r, height: compact ? 4 : 5),
              ] else if (subtitle case final st?)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      st,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: KamFonts.title,
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                        height: 1.05,
                        color: ink,
                        shadows: inkShadows,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
        final card = Stack(
          clipBehavior: Clip.none,
          children: [
            // Seçim/hedef parıltısı çerçevenin kendi şeklini izler.
            if (glow != null && frame != null)
              Positioned.fill(
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(
                    sigmaX: strongGlow ? 7 : 4,
                    sigmaY: strongGlow ? 7 : 4,
                  ),
                  child: ColorFiltered(
                    colorFilter: ColorFilter.mode(
                      glow.withValues(alpha: strongGlow ? 1 : 0.6),
                      BlendMode.srcIn,
                    ),
                    child: Transform.scale(scale: 1.04, child: frame),
                  ),
                ),
              ),
            Positioned(
              left: w * 0.12,
              right: w * 0.12,
              top: h * 0.07,
              bottom: h * 0.2,
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TeamBackdrop(team),
                    if (art case final a?
                        when focus != null || heroPortrait(a) != null)
                      _veil(FocusedArt(a, focus: focus))
                    else if (art case final a?)
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          w * 0.05,
                          h * 0.1,
                          w * 0.05,
                          h * 0.015,
                        ),
                        child: _veil(FocusedArt(a, cache: 360)),
                      )
                    else if (!veiled)
                      ?placeholder,
                  ],
                ),
              ),
            ),
            ?frame,
            if (!locked) plate,
            if (!veiled) ...[
              Positioned(
                top: h * 0.085,
                left: w * 0.13,
                child: ElementBadge(element, size: badge),
              ),
              Positioned(
                top: h * 0.085,
                right: w * 0.13,
                child: RoleBadge(role, size: badge),
              ),
            ],
            if (status || cooldown != null)
              Positioned(
                top: h * 0.085 + badge + 3,
                right: w * 0.13,
                child: Column(
                  children: [
                    if (status)
                      Icon(
                        Icons.auto_awesome,
                        size: 13,
                        color: Hud.gold.withValues(alpha: 0.9),
                      ),
                    if (cooldown != null && !compact)
                      Text(
                        '⏳$cooldown',
                        style: const TextStyle(
                          fontFamily: KamFonts.title,
                          fontSize: 9,
                          color: Hud.bone,
                          shadows: [Shadow(blurRadius: 3)],
                        ),
                      ),
                  ],
                ),
              ),
            if (marker)
              const Positioned(
                top: -15,
                left: 0,
                right: 0,
                child: Center(
                  child: Text(
                    '▼',
                    style: TextStyle(color: Hud.gold, fontSize: 12),
                  ),
                ),
              ),
          ],
        );
        if (!locked) return card;
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [_dim(card), plate],
        );
      },
    );
  }
}

/// Yuvarlak bronz çerçeveli yüz (rakip avatarı): Murat'ın süre halkası
/// görseli çerçeve olur.
class RoundFace extends StatelessWidget {
  const RoundFace(this.unit, {super.key, this.size = 44});

  final Unit? unit;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ring = uiImage(UiAsset.timerRing, cacheWidth: 160);
    final u = unit;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: EdgeInsets.all(size * 0.1),
            child: ClipOval(
              child: u == null
                  ? const ColoredBox(color: Hud.leather)
                  : HeroFace(u),
            ),
          ),
          ring ??
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFC8892E), width: 2),
                ),
              ),
        ],
      ),
    );
  }
}

/// Savaş ekranının deri/bronz küçük kare düğmesi (Kart/Arena, menü): Töz
/// çerçevesi üstünde ikon ve yazı.
class HudSquare extends StatelessWidget {
  const HudSquare({
    super.key,
    required this.child,
    required this.onTap,
    required this.tooltip,
    this.height = 40,
  });

  final Widget child;
  final VoidCallback onTap;
  final String tooltip;
  final double height;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Center(widthFactor: 1, child: child),
    );
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: UiAssets.instance.has(UiAsset.tozButtonNormal)
              ? NineSlice(UiAsset.tozButtonNormal, child: content)
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: Hud.leatherMid,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Hud.bronze, width: 2),
                  ),
                  child: content,
                ),
        ),
      ),
    );
  }
}

/// Küçük durum işareti (Töz kilidi, mühür, Kargaşa bedeli): koyu deri
/// daire, bronz kenar, köz renginde ikon.
class HudMark extends StatelessWidget {
  const HudMark(this.icon, {super.key, required this.tooltip, this.color});

  final IconData icon;
  final String tooltip;
  final Color? color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF3A2A1E),
        border: Border.all(color: const Color(0xFFA9824A), width: 1.5),
      ),
      child: Icon(icon, size: 11, color: color ?? Hud.ember),
    ),
  );
}

/// Ölen kahraman sayısının yanındaki balbal: bozkırda ölünün anısına dikilen,
/// iki eliyle göğsünde kap tutan taş insan heykeli (Murat 18 Ara: haç
/// konsepte aykırı). Kodla çizilir; yüz ve eller oyma çizgiyle.
class BalbalIcon extends StatelessWidget {
  const BalbalIcon({super.key, this.size = 12, this.color = Hud.boneDim});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size * 0.6, size), painter: _BalbalPainter(color));
}

class _BalbalPainter extends CustomPainter {
  _BalbalPainter(this.color);

  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final fill = Paint()..color = color;
    final ink = Paint()..color = Hud.leatherDeep;
    // Baş ve omuzları yuvarlak, aşağı inen dikili taş gövde.
    c.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.2),
        width: w * 0.6,
        height: h * 0.4,
      ),
      fill,
    );
    final body = Path()
      ..moveTo(w * 0.08, h)
      ..lineTo(w * 0.1, h * 0.46)
      ..quadraticBezierTo(w * 0.12, h * 0.36, w * 0.32, h * 0.36)
      ..lineTo(w * 0.68, h * 0.36)
      ..quadraticBezierTo(w * 0.88, h * 0.36, w * 0.9, h * 0.46)
      ..lineTo(w * 0.92, h)
      ..close();
    c.drawPath(body, fill);
    // Oyma: çatık kaşlar, bıyık; kollar göğüste kabı tutar.
    final cut = Paint()
      ..color = Hud.leatherDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, w * 0.07)
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(w * 0.34, h * 0.15), Offset(w * 0.45, h * 0.17), cut);
    c.drawLine(Offset(w * 0.66, h * 0.15), Offset(w * 0.55, h * 0.17), cut);
    c.drawLine(Offset(w * 0.4, h * 0.27), Offset(w * 0.6, h * 0.27), cut);
    final arms = Path()
      ..moveTo(w * 0.14, h * 0.5)
      ..quadraticBezierTo(w * 0.16, h * 0.74, w * 0.38, h * 0.74)
      ..moveTo(w * 0.86, h * 0.5)
      ..quadraticBezierTo(w * 0.84, h * 0.74, w * 0.62, h * 0.74);
    c.drawPath(arms, cut);
    final cup = Path()
      ..moveTo(w * 0.34, h * 0.6)
      ..lineTo(w * 0.66, h * 0.6)
      ..lineTo(w * 0.58, h * 0.78)
      ..lineTo(w * 0.42, h * 0.78)
      ..close();
    c.drawPath(cup, ink);
  }

  @override
  bool shouldRepaint(_BalbalPainter old) => old.color != color;
}
