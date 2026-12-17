/// Savaş ekranı (A düzeni) parçaları: geçici, kodla çizilmiş şekiller.
///
/// Murat'ın Nano Banana görselleri gelince (alt panel, Töz/Saldır butonları,
/// Kut küresi, yedek yuvası, kart çerçeveleri...) bu sınıfların içi görselle
/// değiştirilir; ekran düzeni aynı kalır.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/ui_assets.dart';
import '../app/widgets/nine_slice.dart';
import 'arena/sprites.dart';
import 'heroes.dart';
import 'texts.dart';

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

String heroName(Unit u) => heroById[u.def.id]?.name ?? u.def.id;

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
        Padding(
          padding: EdgeInsets.all(padding),
          child: Image.asset(
            art,
            fit: BoxFit.contain,
            alignment: Alignment.bottomCenter,
            cacheHeight: cache,
          ),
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
    this.onLongPress,
  });

  final Unit unit;
  final double size;
  final bool highlight;

  /// Dinleniyorsa geri dönmesine kalan sıra.
  final int? resting;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final border = highlight ? Hud.gold : Hud.bronze;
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
        onLongPress: onLongPress,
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
            Text(
              w.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: text,
                shadows: const [Shadow(color: Colors.black, blurRadius: 3)],
              ),
            ),
          if (w.subtitle != null || w.icon != null)
            Text(
              w.icon != null ? w.title : w.subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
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
    final frames = w.frames;
    if (frames != null && frames.available) {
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
    required this.onLongPress,
  });

  final BattleState state;

  /// Üst sırada duran taraf.
  final Side top;
  final String? selectedId;
  final String? targetId;
  final Set<Side> targetable;
  final Set<String> ready;
  final void Function(Unit u) onTap;
  final void Function(Unit u) onLongPress;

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
          const ratio = 1.45; // kart yüksekliği / genişliği
          const divider = Text(
            '◆ ◇ ◆ ◇ ◆',
            style: TextStyle(color: Hud.bronze, letterSpacing: 6, fontSize: 11),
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
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Hud.bronze.withValues(alpha: 0.35)),
          color: Colors.black26,
        ),
      );
    }
    final team = teamColor(u.def.team);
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
      border = team;
    }
    final ratio = u.maxHp == 0 ? 0.0 : u.hp / u.maxHp;
    final cds = u.tozCooldowns.where((c) => c > 0);
    return GestureDetector(
      onTap: () => onTap(u),
      onLongPress: () => onLongPress(u),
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
                            '${heroName(u).toUpperCase()} '
                            '${tierRoman[u.tier - 1]}',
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
                              '${u.hp}/${u.maxHp}'
                              '${cds.isEmpty ? '' : '  ⏳${cds.reduce((a, b) => a < b ? a : b)}'}',
                              style: const TextStyle(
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
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: team,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Hud.gold, width: 1),
                      ),
                      child: Text(
                        teamName(u.def.team),
                        style: const TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  if (u.statuses.isNotEmpty)
                    Positioned(
                      top: 4,
                      right: 4,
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
}
