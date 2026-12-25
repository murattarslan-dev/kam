import 'package:flutter/material.dart';

import '../l10n/tx.dart';
import '../screens/settings_screen.dart' show KamPage;
import '../theme.dart';
import 'kam_tabs.dart';
import 'kam_widgets.dart';

/// Önsöz bitmeden kapalı duran yerlerin yazısı (Murat 25 Ara): sohbet, boy
/// ve sıralama. Kuralı sunucu da uygular.
String prologueLockText() => tx(
  'Sohbet, boylar ve sıralama Önsöz bitince açılır.',
  'Chat, clans and rankings open once you finish the Prologue.',
);

/// Kapalı ekranın yerine çizilen sayfa.
class PrologueLockPage extends StatelessWidget {
  const PrologueLockPage({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) =>
      KamPage(title: title, children: const [PrologueLockNote()]);
}

/// Kilit yazısı ve hikayeye dönüş düğmesi.
class PrologueLockNote extends StatelessWidget {
  const PrologueLockNote({super.key});

  @override
  Widget build(BuildContext context) => KamPanel(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.lock_outline, size: 40, color: KamColors.gold),
        const SizedBox(height: 10),
        Text(
          prologueLockText(),
          textAlign: TextAlign.center,
          style: const TextStyle(color: KamColors.bone),
        ),
        if (Navigator.of(context).canPop()) ...[
          const SizedBox(height: 14),
          KamSmallButton(
            label: tx('Hikayeye dön', 'Back to the story'),
            icon: Icons.auto_stories,
            onTap: () => Navigator.of(context).popUntil((r) => r.isFirst),
          ),
        ],
      ],
    ),
  );
}
