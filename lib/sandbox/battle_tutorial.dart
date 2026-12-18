/// Savaş öğreticisi (Murat 18 Ara): telefonu ilk kez eline alan birine bile
/// savaşın her düğmesini sırayla gösterir. Her adımda ekranın bir parçası
/// aydınlanır, gerisi kararır ve dokunulmaz; öğreticinin sözü kutuda durur.
/// Kutu kendiliğinden kapanmaz: oyuncu Devam'a basar ya da istenen hamleyi
/// yapar.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/theme.dart';
import '../app/ui_assets.dart';
import '../app/widgets/kam_dialog.dart';
import 'battle_hud.dart';

/// Öğreticinin gösterebileceği yerler. Savaş ekranı her birini bir
/// GlobalKey ile işaretler.
enum TutAnchor {
  opponentBar,
  arena,
  selectedCard,
  toz1,
  toz2,
  evolve,
  swap,
  withdraw,
  kut,
  miracle,
  endTurn,
  targetStrip,
  log,
  retreat,
  viewToggle,
  hint,
}

/// Adımın bitmesi için beklenen.
sealed class TutWait {
  const TutWait();
}

/// Devam düğmesi.
class TutNext extends TutWait {
  const TutNext();
}

/// Oyuncu bu kahramanı seçti.
class TutSelect extends TutWait {
  const TutSelect(this.unitId);

  final String unitId;
}

/// Oyuncu bir düşmanı hedef aldı.
class TutTarget extends TutWait {
  const TutTarget();
}

/// Oyuncu bu hamleyi yaptı (motor kabul etti).
class TutAction extends TutWait {
  const TutAction(this.test);

  final bool Function(BattleAction action) test;
}

class TutStep {
  const TutStep(
    this.text, {
    this.anchor,
    this.unitId,
    this.wait = const TutNext(),
    this.skipIf,
  });

  final String text;

  /// Aydınlanan düğme/alan; [unitId] verilirse arenadaki o kahraman.
  final TutAnchor? anchor;
  final String? unitId;
  final TutWait wait;

  /// Durum buna uymuyorsa (ör. Kut yetmiyor, kahraman öldü) adım atlanır.
  final bool Function(BattleState state)? skipIf;
}

/// Karartma, delik ve söz kutusu.
class TutorialOverlay extends StatelessWidget {
  const TutorialOverlay({
    super.key,
    required this.step,
    required this.hole,
    required this.speaker,
    required this.face,
    required this.onNext,
    required this.pulse,
  });

  final TutStep step;

  /// Aydınlanan alan (bu katmanın koordinatlarında); null ise her yer kararır.
  final Rect? hole;
  final String speaker;
  final Widget face;
  final VoidCallback onNext;

  /// 0-1 arası nabız (çerçeve parlaması).
  final double pulse;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        final h = hole?.inflate(6).intersect(Offset.zero & size);
        final waitsMove = step.wait is! TutNext;
        // Kutu, aydınlanan yerin karşı yarısında durur.
        final boxOnTop = h == null || h.center.dy > size.height * 0.5;
        Widget block(Rect r) => Positioned.fromRect(
          rect: r,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
          ),
        );
        return Stack(
          children: [
            IgnorePointer(
              child: CustomPaint(size: size, painter: _DimPainter(h, pulse)),
            ),
            // Deliğin dışı dokunulmaz; delik yalnız hamle beklenirken açık.
            if (h == null || !waitsMove)
              block(Offset.zero & size)
            else ...[
              block(Rect.fromLTRB(0, 0, size.width, h.top)),
              block(Rect.fromLTRB(0, h.bottom, size.width, size.height)),
              block(Rect.fromLTRB(0, h.top, h.left, h.bottom)),
              block(Rect.fromLTRB(h.right, h.top, size.width, h.bottom)),
            ],
            // Testler ve erişilebilirlik için aydınlanan yerin işareti.
            if (h != null)
              Positioned.fromRect(
                rect: h,
                child: const IgnorePointer(
                  child: SizedBox.expand(key: ValueKey('tut-hole')),
                ),
              ),
            Positioned(
              left: 10,
              right: 10,
              top: boxOnTop ? MediaQuery.paddingOf(context).top + 8 : null,
              bottom: boxOnTop
                  ? null
                  : MediaQuery.paddingOf(context).bottom + 10,
              child: Center(
                child: CoachSpeech(
                  speaker: speaker,
                  face: face,
                  text: step.text,
                  onNext: waitsMove ? null : onNext,
                  hint: 'Parlayan yere dokun',
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Öğreticinin konuşma kutusu: hikayedeki rulo parşömen ve isim etiketi,
/// solda yuvarlak yüz. [onNext] verilirse DEVAM düğmesi, yoksa [hint] yazar
/// (ör. "Parlayan yere dokun"). Savaştaki öğretici sözleri de bunu kullanır.
class CoachSpeech extends StatelessWidget {
  const CoachSpeech({
    super.key,
    required this.speaker,
    required this.face,
    required this.text,
    this.onNext,
    this.nextLabel = 'DEVAM',
    this.hint,
    this.leading,
  });

  final String speaker;
  final Widget face;
  final String text;
  final VoidCallback? onNext;
  final String nextLabel;
  final String? hint;

  /// İsim etiketinin yanındaki küçük işaret (ör. etki simgesi).
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final parchment = UiAssets.instance.has(UiAsset.dialogBox);
    final ink = parchment ? KamColors.ink : KamColors.bone;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onNext ?? () {},
      child: ConstrainedBox(
        key: ValueKey('tut-$text'),
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              KamDialogBox(
                padding: parchment
                    ? const EdgeInsets.fromLTRB(32, 36, 32, 30)
                    : const EdgeInsets.fromLTRB(16, 22, 16, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Hud.leather,
                        border: Border.all(color: KamColors.bronze, width: 2),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: face,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            text,
                            style: TextStyle(
                              fontFamily: KamFonts.body,
                              fontSize: 14,
                              height: 1.35,
                              color: ink,
                            ),
                          ),
                          if (onNext != null)
                            Align(
                              alignment: Alignment.centerRight,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: HudButton(
                                  onPressed: onNext,
                                  title: nextLabel,
                                  width: 104,
                                  height: 40,
                                  fill: const [
                                    Color(0xFFC8892E),
                                    Color(0xFF8A5420),
                                  ],
                                  accent: Hud.gold,
                                  textColor: Hud.gold,
                                  frames: HudFrames.toz,
                                ),
                              ),
                            )
                          else if (hint != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.touch_app,
                                    size: 15,
                                    color: parchment
                                        ? KamColors.emberDark
                                        : Hud.gold,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      hint!,
                                      style: TextStyle(
                                        fontFamily: KamFonts.title,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: parchment
                                            ? KamColors.emberDark
                                            : Hud.gold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: parchment ? 34 : 14,
                top: -16,
                child: KamNamePlate(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        speaker,
                        style: const TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: KamColors.gold,
                        ),
                      ),
                      if (leading != null) ...[
                        const SizedBox(width: 6),
                        leading!,
                      ],
                    ],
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

class _DimPainter extends CustomPainter {
  _DimPainter(this.hole, this.pulse);

  final Rect? hole;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Path()..addRect(Offset.zero & size);
    final h = hole;
    if (h == null) {
      canvas.drawPath(all, Paint()..color = const Color(0xC0000000));
      return;
    }
    final r = RRect.fromRectAndRadius(h, const Radius.circular(10));
    // Çift-tek dolgu: dış dikdörtgen kararır, delik açık kalır.
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(r),
      Paint()..color = const Color(0xC8000000),
    );
    final glow = 0.5 + 0.5 * math.sin(pulse * math.pi * 2);
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 + 1.5 * glow
        ..color = Hud.gold.withValues(alpha: 0.6 + 0.4 * glow),
    );
  }

  @override
  bool shouldRepaint(_DimPainter old) => old.hole != hole || old.pulse != pulse;
}
