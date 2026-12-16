import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';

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
          Center(
            child: SingleChildScrollView(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 480),
                padding: const EdgeInsets.all(32),
                child: KamPanel(
                  padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SlotIcon(asset, icon, size: 64),
                      const SizedBox(height: 16),
                      Text(
                        kamUpper(context, l.comingSoonTitle),
                        style: const TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w700,
                          fontSize: 22,
                          letterSpacing: 3,
                          color: KamColors.gold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(l.comingSoonBody, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      const OrhunStrip(size: 12, opacity: 0.5),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
