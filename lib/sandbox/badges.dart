/// Element ve rol rozetleri: kartta, alt panelde ve arenada can çubuğunun
/// iki yanında. Motifler Anadolu kilim motiflerinden (Murat 17 Ara), renkler
/// kök boya tonlarından; kodla çizilir, Nano Banana ikonları gelince
/// görselle değişebilir.
///
/// Element motifleri: Od = muska (yukarı üçgenler, alev), Sub = su yolu
/// (zikzak), Toprak = bereket (içi tohumlu baklava), Ağaç = hayat ağacı,
/// Temür = bukağı (birbirine geçmiş iki halka, demir zincir), Yel = yıldız
/// (rüzgâr gülü).
/// Rol motifleri: Önder = koçboynuzu (güç, yiğitlik), Vurucu = kurt izi,
/// Kalkan = göz (nazara karşı koruma), Yardımcı = elibelinde (analık, şefkat).
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/ui_assets.dart';
import 'texts.dart';
import '../app/l10n/tx.dart';

/// Murat'ın Nano Banana kilim ikonu (assets/ui/icon_el_*.webp,
/// icon_role_*.webp); yoksa kodla çizilen motif görünür.
Widget? _artIcon(String name, double size) {
  final path = 'assets/ui/icon_$name.webp';
  if (!UiAssets.instance.hasPath(path)) return null;
  return Image.asset(
    path,
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    cacheWidth: 128,
  );
}

/// Ak yün: motiflerin rengi.
const _wool = Color(0xFFEDE2C6);

/// Kara yün: rozet halkası.
const _dark = Color(0xFF241812);

/// Rozetin içinde motifi çizer; [k] 0..1 birim kareden piksele.
typedef _Motif = void Function(Canvas c, Size s, Paint fill, Paint line);

Offset _p(Size s, double x, double y) => Offset(x * s.width, y * s.height);

Path _poly(Size s, List<double> xy) {
  final p = Path()..moveTo(xy[0] * s.width, xy[1] * s.height);
  for (var i = 2; i < xy.length; i += 2) {
    p.lineTo(xy[i] * s.width, xy[i + 1] * s.height);
  }
  return p..close();
}

Path _diamond(Size s, double cx, double cy, double r) =>
    _poly(s, [cx, cy - r, cx + r, cy, cx, cy + r, cx - r, cy]);

final Map<HeroElement, _Motif> _elementMotifs = {
  // Muska: büyük yukarı üçgen, içinde boşluk, tepesinde alev dili.
  HeroElement.od: (c, s, f, l) {
    c.drawPath(_poly(s, [0.5, 0.22, 0.82, 0.8, 0.18, 0.8]), f);
    c.drawPath(
      _poly(s, [0.5, 0.48, 0.64, 0.72, 0.36, 0.72]),
      Paint()..blendMode = BlendMode.clear,
    );
    c.drawPath(_diamond(s, 0.5, 0.12, 0.07), f);
  },
  // Su yolu: iki sıra zikzak.
  HeroElement.sub: (c, s, f, l) {
    for (final y in [0.38, 0.64]) {
      final p = Path()..moveTo(_p(s, 0.12, y).dx, _p(s, 0.12, y).dy);
      for (var i = 1; i <= 4; i++) {
        final x = 0.12 + i * 0.19;
        p.lineTo(x * s.width, (y + (i.isOdd ? -0.11 : 0)) * s.height);
      }
      c.drawPath(p, l);
    }
  },
  // Bereket: baklava, içinde dört tohum.
  HeroElement.toprak: (c, s, f, l) {
    c.drawPath(_diamond(s, 0.5, 0.5, 0.36), l);
    for (final (dx, dy) in [
      (0.0, -0.13),
      (0.13, 0.0),
      (0.0, 0.13),
      (-0.13, 0.0),
    ]) {
      c.drawPath(_diamond(s, 0.5 + dx, 0.5 + dy, 0.055), f);
    }
  },
  // Hayat ağacı: gövde ve yukarı açılan üç kat dal.
  HeroElement.agac: (c, s, f, l) {
    c.drawLine(_p(s, 0.5, 0.12), _p(s, 0.5, 0.88), l);
    for (final (y, w) in [(0.3, 0.16), (0.5, 0.24), (0.7, 0.3)]) {
      c.drawLine(_p(s, 0.5, y + 0.06), _p(s, 0.5 - w, y - 0.08), l);
      c.drawLine(_p(s, 0.5, y + 0.06), _p(s, 0.5 + w, y - 0.08), l);
    }
  },
  // Bukağı: birbirine geçmiş iki baklava halka.
  HeroElement.temur: (c, s, f, l) {
    c.drawPath(_diamond(s, 0.37, 0.5, 0.25), l);
    c.drawPath(_diamond(s, 0.63, 0.5, 0.25), l);
  },
  // Yıldız: sekiz kollu rüzgâr gülü.
  HeroElement.yel: (c, s, f, l) {
    c.drawPath(
      _poly(s, [
        0.5,
        0.1,
        0.6,
        0.4,
        0.9,
        0.5,
        0.6,
        0.6,
        0.5,
        0.9,
        0.4,
        0.6,
        0.1,
        0.5,
        0.4,
        0.4,
      ]),
      f,
    );
    c.drawPath(
      _poly(s, [
        0.22,
        0.22,
        0.5,
        0.42,
        0.78,
        0.22,
        0.58,
        0.5,
        0.78,
        0.78,
        0.5,
        0.58,
        0.22,
        0.78,
        0.42,
        0.5,
      ]),
      f,
    );
  },
};

final Map<Role, _Motif> _roleMotifs = {
  // Koçboynuzu: gövde ve iki yana kıvrılan boynuzlar.
  Role.onder: (c, s, f, l) {
    c.drawLine(_p(s, 0.5, 0.88), _p(s, 0.5, 0.42), l);
    for (final side in [-1.0, 1.0]) {
      final p = Path()
        ..moveTo(_p(s, 0.5, 0.42).dx, _p(s, 0.5, 0.42).dy)
        ..lineTo(
          _p(s, 0.5 + side * 0.3, 0.16).dx,
          _p(s, 0.5 + side * 0.3, 0.16).dy,
        )
        ..lineTo(
          _p(s, 0.5 + side * 0.36, 0.42).dx,
          _p(s, 0.5 + side * 0.36, 0.42).dy,
        )
        ..lineTo(
          _p(s, 0.5 + side * 0.22, 0.42).dx,
          _p(s, 0.5 + side * 0.22, 0.42).dy,
        );
      c.drawPath(p, l);
    }
  },
  // Kurt izi: büyük taban, üstte dört parmak.
  Role.vurucu: (c, s, f, l) {
    c.drawPath(_diamond(s, 0.5, 0.64, 0.2), f);
    for (final (x, y) in [(0.22, 0.4), (0.4, 0.24), (0.6, 0.24), (0.78, 0.4)]) {
      c.drawPath(_diamond(s, x, y, 0.08), f);
    }
  },
  // Göz: baklava içinde baklava, ortada bebek.
  Role.kalkan: (c, s, f, l) {
    c.drawPath(_diamond(s, 0.5, 0.5, 0.38), l);
    c.drawPath(_diamond(s, 0.5, 0.5, 0.2), l);
    c.drawPath(_diamond(s, 0.5, 0.5, 0.06), f);
  },
  // Elibelinde: baş, eller belde, etek.
  Role.yardimci: (c, s, f, l) {
    c.drawPath(_diamond(s, 0.5, 0.17, 0.09), f);
    c.drawPath(_poly(s, [0.5, 0.3, 0.8, 0.46, 0.5, 0.56, 0.2, 0.46]), l);
    c.drawPath(_poly(s, [0.5, 0.56, 0.74, 0.88, 0.26, 0.88]), f);
  },
};

class _MotifPainter extends CustomPainter {
  _MotifPainter(this.motif, this.color);

  final _Motif motif;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.width * 0.11).clamp(1.0, 4.0)
      ..strokeJoin = StrokeJoin.miter
      ..strokeCap = StrokeCap.square;
    canvas.saveLayer(Offset.zero & size, Paint());
    motif(canvas, size, fill, line);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MotifPainter old) =>
      old.motif != motif || old.color != color;
}

/// Yuvarlak element rozeti: kök boya renginde zemin, ak yün motif.
class ElementBadge extends StatelessWidget {
  const ElementBadge(this.element, {super.key, this.size = 16});

  final HeroElement element;
  final double size;

  @override
  Widget build(BuildContext context) {
    final art = _artIcon('el_${element.name}', size);
    return Tooltip(
      message: elementName(element),
      child:
          art ??
          Container(
            width: size,
            height: size,
            padding: EdgeInsets.all(size * 0.17),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: elementColor(element),
              border: Border.all(color: _dark, width: size * 0.09),
            ),
            child: CustomPaint(
              painter: _MotifPainter(_elementMotifs[element]!, _wool),
            ),
          ),
    );
  }
}

/// Köşeli rol rozeti: kara yün zemin, bronz çerçeve, ak yün motif.
class RoleBadge extends StatelessWidget {
  const RoleBadge(this.role, {super.key, this.size = 16});

  final Role role;
  final double size;

  @override
  Widget build(BuildContext context) {
    final art = _artIcon('role_${role.name}', size);
    return Tooltip(
      message: roleName(role),
      child:
          art ??
          Container(
            width: size,
            height: size,
            padding: EdgeInsets.all(size * 0.18),
            decoration: BoxDecoration(
              color: _dark,
              borderRadius: BorderRadius.circular(size * 0.2),
              border: Border.all(
                color: const Color(0xFFC8892E),
                width: size * 0.08,
              ),
            ),
            child: CustomPaint(
              painter: _MotifPainter(_roleMotifs[role]!, _wool),
            ),
          ),
    );
  }
}

/// Kademe rozeti: kara zemin, altın çerçeve, Roma rakamı. İsimden ayrı
/// dursun diye ikon gibi çizilir (Murat 17 Ara).
class TierBadge extends StatelessWidget {
  const TierBadge(this.tier, {super.key, this.size = 16});

  final int tier;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tx(
        '${tierRoman[tier - 1]}. kademe',
        'Tier ${tierRoman[tier - 1]}',
      ),
      // Rol rozetleriyle aynı aile: koyu deri kare, bronz çerçeve, ak yün
      // rengi rakam (kilim ikonlarının tonları).
      child: Container(
        height: size,
        constraints: BoxConstraints(minWidth: size),
        padding: EdgeInsets.symmetric(horizontal: size * 0.16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF3A2A1E),
          borderRadius: BorderRadius.circular(size * 0.22),
          border: Border.all(color: const Color(0xFFA9824A), width: size * 0.1),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 2)],
        ),
        child: Text(
          tierRoman[tier - 1],
          style: TextStyle(
            fontFamily: 'Cinzel',
            fontWeight: FontWeight.w900,
            fontSize: size * 0.5,
            height: 1,
            color: _wool,
          ),
        ),
      ),
    );
  }
}
