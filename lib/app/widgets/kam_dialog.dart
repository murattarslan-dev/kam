/// Hikaye ve savaştaki konuşma kutusu ile isim etiketi (Murat'ın rulo
/// parşömeni ve kırmızı deri etiketi; görsel yoksa genel panel).
library;

import 'package:flutter/material.dart';

import '../theme.dart';
import '../ui_assets.dart';
import 'kam_widgets.dart';
import 'nine_slice.dart';

/// Konuşma kutusu: Murat'ın görseli varsa 9-slice, yoksa genel panel.
class KamDialogBox extends StatelessWidget {
  const KamDialogBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(40, 42, 40, 38),
  });

  final Widget child;

  /// İç boşluk (parşömen görseli varken rulo ve kilim şeritlerine göre).
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    if (!UiAssets.instance.has(UiAsset.dialogBox)) {
      return KamPanel(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 16),
        child: child,
      );
    }
    return NineSlice(
      UiAsset.dialogBox,
      child: Padding(padding: padding, child: child),
    );
  }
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
