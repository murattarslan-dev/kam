import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';

/// Henüz yapılmayan bölümler için geçici ekran.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({
    super.key,
    required this.title,
    required this.asset,
    required this.icon,
  });

  final String title;
  final UiAsset asset;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(kamUpper(context, title)),
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: KamIconButton(
            asset: UiAsset.iconBack,
            icon: Icons.arrow_back,
            tooltip: l.back,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const KamBackdrop(asset: UiAsset.homeBackgroundS1),
          ComingSoonPanel(asset: asset, icon: icon),
        ],
      ),
    );
  }
}

/// "Yakında" paneli: hem ayrı ekranda hem ana sayfanın sekmelerinde.
class ComingSoonPanel extends StatelessWidget {
  const ComingSoonPanel({
    super.key,
    required this.asset,
    required this.icon,
    this.title,
    this.body,
    this.action,
  });

  final UiAsset asset;
  final IconData icon;

  /// Panelin üstünde gösterilecek bölüm adı (sekmelerde).
  final String? title;

  /// Varsayılan "yakında" açıklaması yerine metin.
  final String? body;

  /// Altta isteğe bağlı buton.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Center(
      child: SingleChildScrollView(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.all(28),
          child: ParchmentBox(
            padding: const EdgeInsets.fromLTRB(40, 40, 40, 34),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SlotIcon(asset, icon, size: 64),
                const SizedBox(height: 16),
                Text(
                  kamUpper(context, title ?? l.comingSoonTitle),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 22,
                    letterSpacing: 3,
                    color: KamColors.ink,
                  ),
                ),
                if (title != null && body == null) ...[
                  const SizedBox(height: 4),
                  Text(
                    kamUpper(context, l.comingSoonTitle),
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontSize: 13,
                      letterSpacing: 2,
                      color: KamColors.inkDim,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(body ?? l.comingSoonBody, textAlign: TextAlign.center),
                if (action != null) ...[const SizedBox(height: 18), action!],
                const SizedBox(height: 16),
                const OrhunStrip(
                  size: 12,
                  opacity: 0.5,
                  color: KamColors.inkDim,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
