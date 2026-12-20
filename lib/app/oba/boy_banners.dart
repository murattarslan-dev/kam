import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/tx.dart';

/// Boy sancakları (Murat 20 Ara): kahraman portreleri yerine 24 Oğuz
/// boyunun sancağı. Kırlangıç kuyruklu kumaş, rengi boyun soyundan geldiği
/// handan (Gün, Ay, Yıldız, Gök, Dağ, Deniz), ortasında boyun tamgası.
/// Tamgalar Divânu Lügati't-Türk tablosuna göre (Murat'ın onayladığı taslak
/// v2: /mnt/project-files/ui/v3/boy/sancak_taslak_v2.png). obalar.banner bu
/// listedeki kimliği tutar; eski kayıtlarda kahraman kimliği olabilir, onlar
/// [boySancakOf] ile sabit bir sancağa düşer.
enum BoyHan {
  gun(Color(0xFF8E2A1C), Color(0xFFD9A441), Color(0xFFD9A441)),
  ay(Color(0xFFD8D2C2), Color(0xFF7D6A45), Color(0xFF3A2A18)),
  yildiz(Color(0xFF1F2F5A), Color(0xFFD9A441), Color(0xFFD9A441)),
  gok(Color(0xFF2F6F9A), Color(0xFFE8DCC0), Color(0xFFE8DCC0)),
  dag(Color(0xFF5A3A22), Color(0xFFD9A441), Color(0xFFD9A441)),
  deniz(Color(0xFF1D5560), Color(0xFFE8DCC0), Color(0xFFE8DCC0));

  const BoyHan(this.cloth, this.edge, this.ink);

  /// Kumaş, kenar ve tamga rengi.
  final Color cloth;
  final Color edge;
  final Color ink;

  String get label => switch (this) {
    gun => tx('Gün Han soyu', 'Line of Gün Khan'),
    ay => tx('Ay Han soyu', 'Line of Ay Khan'),
    yildiz => tx('Yıldız Han soyu', 'Line of Yıldız Khan'),
    gok => tx('Gök Han soyu', 'Line of Gök Khan'),
    dag => tx('Dağ Han soyu', 'Line of Dağ Khan'),
    deniz => tx('Deniz Han soyu', 'Line of Deniz Khan'),
  };
}

@immutable
class BoySancak {
  const BoySancak(this.id, this.name, this.han, this.tamga);

  /// obalar.banner değeri (yalnız Latin harf, sunucu kuralı).
  final String id;

  /// Boyun adı (özel ad, çevrilmez).
  final String name;
  final BoyHan han;

  /// Tamga, 0-100 kutuda SVG yol dizisi (M, L, H, V, Q, C, Z).
  final String tamga;
}

const List<BoySancak> boySancaklari = [
  BoySancak(
    'kayi',
    'Kayı',
    BoyHan.gun,
    'M22 15 V85 M37 15 L50 85 L63 15 M78 15 V85',
  ),
  BoySancak(
    'bayat',
    'Bayat',
    BoyHan.gun,
    'M18 15 V85 M32 15 V85 M54 85 V15 M42 32 L54 15 L66 32 M82 15 V85',
  ),
  BoySancak(
    'alkaevli',
    'Alkaevli',
    BoyHan.gun,
    'M20 14 H85 M25 28 H80 M38 28 L82 58 H38 M38 28 V80 Q38 92 26 84',
  ),
  BoySancak(
    'karaevli',
    'Karaevli',
    BoyHan.gun,
    'M12 42 H40 V64 H12 Z M50 66 Q70 32 92 66',
  ),
  BoySancak(
    'yazir',
    'Yazır',
    BoyHan.ay,
    'M62 12 L28 46 M74 12 L40 46 M86 12 L52 46 M90 22 L22 85 H88',
  ),
  BoySancak(
    'doger',
    'Döğer',
    BoyHan.ay,
    'M22 15 V85 M40 15 L62 58 M86 15 L62 58 M62 58 C50 72 56 86 64 84 C72 82 72 70 62 58',
  ),
  BoySancak(
    'dodurga',
    'Dodurga',
    BoyHan.ay,
    'M14 15 L33 85 L50 15 M52 85 L70 15 L88 85',
  ),
  BoySancak(
    'yaparli',
    'Yaparlı',
    BoyHan.ay,
    'M14 22 H86 M35 22 V85 M65 22 V85',
  ),
  BoySancak(
    'avsar',
    'Avşar',
    BoyHan.yildiz,
    'M36 24 L52 12 V58 L34 85 M52 58 L70 85',
  ),
  BoySancak(
    'kizik',
    'Kızık',
    BoyHan.yildiz,
    'M38 14 L56 44 M78 12 L56 44 V82 H28',
  ),
  BoySancak(
    'begdili',
    'Beğdili',
    BoyHan.yildiz,
    'M10 72 H92 M24 72 L44 52 M58 30 L86 72 M86 30 L58 72',
  ),
  BoySancak('karkin', 'Karkın', BoyHan.yildiz, 'M20 15 L42 85 V15 M64 15 V85'),
  BoySancak(
    'bayindir',
    'Bayındır',
    BoyHan.gok,
    'M28 15 H74 V38 H28 M28 15 V76 H76 V60',
  ),
  BoySancak(
    'pecenek',
    'Peçenek',
    BoyHan.gok,
    'M14 20 L52 50 L14 80 M86 15 V85 M52 50 C52 37 72 37 72 50 C72 63 52 63 52 50',
  ),
  BoySancak(
    'cavuldur',
    'Çavuldur',
    BoyHan.gok,
    'M12 76 Q50 8 88 76 M28 76 Q50 36 72 76',
  ),
  BoySancak('cepni', 'Çepni', BoyHan.gok, 'M86 18 L18 56 M20 38 L86 80'),
  BoySancak(
    'salur',
    'Salur',
    BoyHan.dag,
    'M28 85 V15 L48 52 L62 15 V85 M52 26 L62 14 L72 26',
  ),
  BoySancak(
    'eymur',
    'Eymür',
    BoyHan.dag,
    'M50 14 L62 30 L50 46 L38 30 Z M50 46 V88 M24 60 H76',
  ),
  BoySancak(
    'alayundlu',
    'Alayundlu',
    BoyHan.dag,
    'M50 12 V44 M20 44 H80 M20 60 H80 M20 76 H80',
  ),
  BoySancak(
    'uregir',
    'Üregir',
    BoyHan.dag,
    'M14 76 H34 V32 H54 V18 M44 42 H88 M44 57 H88 M44 72 H88',
  ),
  BoySancak('igdir', 'Iğdır', BoyHan.deniz, 'M76 14 L30 46 H72 L24 86'),
  BoySancak(
    'bugduz',
    'Büğdüz',
    BoyHan.deniz,
    'M18 18 H74 M40 18 L36 42 H86 L30 82 H86',
  ),
  BoySancak(
    'yiva',
    'Yıva',
    BoyHan.deniz,
    'M26 14 L48 54 M74 14 L48 54 L30 86 M62 34 L82 86',
  ),
  BoySancak(
    'kinik',
    'Kınık',
    BoyHan.deniz,
    'M30 14 V86 M30 62 Q52 34 86 40 Q76 28 62 30',
  ),
];

/// Kimliğe göre sancak; bilinmeyen (eski kahraman kimliği) sabit birine
/// düşer.
BoySancak boySancakOf(String id) {
  for (final s in boySancaklari) {
    if (s.id == id) return s;
  }
  final h = id.codeUnits.fold<int>(0, (a, c) => (a * 31 + c) & 0x7fffffff);
  return boySancaklari[h % boySancaklari.length];
}

/// Sancak çizimi. [size] yüksekliktir; genişlik 0,8 katı.
class BoySancakView extends StatelessWidget {
  const BoySancakView(this.sancak, {super.key, this.size = 48});

  final BoySancak sancak;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: sancak.name,
    child: SizedBox(
      width: size * 0.8,
      height: size,
      child: CustomPaint(painter: _SancakPainter(sancak)),
    ),
  );
}

class _SancakPainter extends CustomPainter {
  _SancakPainter(this.s);

  final BoySancak s;

  @override
  void paint(Canvas canvas, Size size) {
    // Taslak 128x160 birimlik bir kutuda çizildi.
    final k = math.min(size.width / 128, size.height / 160);
    canvas.save();
    canvas.translate((size.width - 128 * k) / 2, (size.height - 160 * k) / 2);
    canvas.scale(k);
    final han = s.han;
    // Direk, ucunda mızrak başı, yanında tuğ.
    canvas.drawLine(
      const Offset(10, 6),
      const Offset(10, 158),
      Paint()
        ..color = const Color(0xFF6B4A2A)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(10, 0)
        ..lineTo(5, 12)
        ..lineTo(15, 12)
        ..close(),
      Paint()..color = const Color(0xFFC9A44A),
    );
    canvas.drawPath(
      Path()
        ..moveTo(5, 14)
        ..quadraticBezierTo(0, 32, 3, 50)
        ..moveTo(10, 14)
        ..quadraticBezierTo(8, 34, 10, 54)
        ..moveTo(15, 14)
        ..quadraticBezierTo(20, 32, 17, 50),
      Paint()
        ..color = const Color(0xFF2A1D14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    // Kırlangıç kuyruklu kumaş.
    final cloth = Path()
      ..moveTo(13, 18)
      ..lineTo(124, 18)
      ..lineTo(104, 80)
      ..lineTo(124, 142)
      ..lineTo(13, 142)
      ..close();
    canvas.drawPath(
      cloth,
      Paint()
        ..shader = LinearGradient(
          colors: [han.cloth, han.cloth.withValues(alpha: 0.85)],
        ).createShader(const Rect.fromLTWH(13, 18, 111, 124)),
    );
    canvas.drawPath(
      cloth,
      Paint()
        ..color = han.edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
    // Tamga.
    canvas.save();
    canvas.translate(24, 40);
    canvas.scale(0.8);
    canvas.drawPath(
      svgPath(s.tamga),
      Paint()
        ..color = han.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SancakPainter old) => old.s != s;
}

/// Mutlak komutlu basit SVG yolu (M, L, H, V, Q, C, Z).
Path svgPath(String d) {
  final path = Path();
  final tokens = RegExp(
    r'[MLHVQCZ]|-?\d+(?:\.\d+)?',
  ).allMatches(d).map((m) => m[0]!).toList();
  var i = 0;
  var cmd = 'M';
  double x = 0, y = 0;
  double n() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    if (RegExp(r'^[MLHVQCZ]$').hasMatch(tokens[i])) cmd = tokens[i++];
    switch (cmd) {
      case 'M':
        x = n();
        y = n();
        path.moveTo(x, y);
        cmd = 'L';
      case 'L':
        x = n();
        y = n();
        path.lineTo(x, y);
      case 'H':
        x = n();
        path.lineTo(x, y);
      case 'V':
        y = n();
        path.lineTo(x, y);
      case 'Q':
        final cx = n(), cy = n();
        x = n();
        y = n();
        path.quadraticBezierTo(cx, cy, x, y);
      case 'C':
        final c1x = n(), c1y = n(), c2x = n(), c2y = n();
        x = n();
        y = n();
        path.cubicTo(c1x, c1y, c2x, c2y, x, y);
      case 'Z':
        path.close();
        // Z'den sonra sayı gelmemeli; gelirse atlanır (sonsuz döngü olmasın).
        if (i < tokens.length && !RegExp(r'^[MLHVQCZ]$').hasMatch(tokens[i])) {
          i++;
        }
    }
  }
  return path;
}
