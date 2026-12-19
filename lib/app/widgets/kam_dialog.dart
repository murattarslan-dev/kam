/// Hikayedeki konuşma kutusu (koyu deri panel) ve isim etiketi (Murat'ın
/// kırmızı deri etiketi; görsel yoksa genel çerçeve).
library;

import 'package:flutter/material.dart';

import '../theme.dart';
import '../ui_assets.dart';
import 'kam_widgets.dart';
import 'nine_slice.dart';

/// Konuşma kutusu: koyu deri panel (Murat 19 Ara: hikayede parşömen değil,
/// önceki deri zemin). Rulo parşömen görseli (UiAsset.dialogBox) yalnız
/// parşömen diyaloglarında.
class KamDialogBox extends StatelessWidget {
  const KamDialogBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(18, 22, 18, 16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) =>
      KamPanel(padding: padding, child: child);
}

class KamNamePlate extends StatelessWidget {
  const KamNamePlate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!UiAssets.instance.has(UiAsset.namePlate)) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        decoration: BoxDecoration(
          color: KamColors.leatherDeep,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: KamColors.gold, width: 1.5),
        ),
        child: child,
      );
    }
    return SizedBox(
      height: 38,
      child: NineSlice(
        UiAsset.namePlate,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Center(widthFactor: 1, child: child),
        ),
      ),
    );
  }
}
