import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';
import '../screens/settings_screen.dart' show KamPage;
import '../theme.dart';
import '../widgets/kam_tabs.dart';
import '../widgets/kam_widgets.dart';
import 'notice_prefs.dart';
import 'push_service.dart';
import '../analytics/play_log.dart';

/// Bildirim ayarları (Murat 24 Ara): telefon bildirimleri tür tür,
/// sohbet rozetleri sohbet sohbet kapatılır.
class NoticeSettingsScreen extends StatefulWidget {
  const NoticeSettingsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const Seen('bildirim_ayarlari'),
      builder: (_) => const NoticeSettingsScreen(),
    ),
  );

  @override
  State<NoticeSettingsScreen> createState() => _NoticeSettingsScreenState();
}

class _NoticeSettingsScreenState extends State<NoticeSettingsScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PushService.instance.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Telefonun ayarlarından dönülünce izin yeniden okunur.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) PushService.instance.refresh();
  }

  @override
  Widget build(BuildContext context) => KamPage(
    title: tx('Bildirimler', 'Notifications'),
    children: [
      // Web'de (test) bildirim gelmez ama ayar telefondaki oyun için geçerli.
      if (PushService.supported || kIsWeb) ...[
        KamPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(tx('Telefon bildirimleri', 'Phone notifications')),
              if (PushService.supported) const _PermissionNote(),
              for (final k in PushKind.values)
                _ToggleRow(
                  label: k.label,
                  hint: k.hint,
                  value: NoticePrefs.push(k),
                  onChanged: (v) => setState(() {
                    NoticePrefs.setPush(k, v);
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
      KamPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(tx('Sohbet rozetleri', 'Chat badges')),
            Text(
              tx(
                'Oyunun içindeki okunmamış mesaj sayıları.',
                'Unread message counts inside the game.',
              ),
              style: const TextStyle(fontSize: 12.5, color: KamColors.boneDim),
            ),
            const SizedBox(height: 4),
            for (final b in ChatBadge.values)
              _ToggleRow(
                label: b.label,
                value: NoticePrefs.badge(b),
                onChanged: (v) => setState(() {
                  NoticePrefs.setBadge(b, v);
                }),
              ),
          ],
        ),
      ),
    ],
  );
}

/// Telefon izin vermiyorsa: neden bildirim gelmediği ve açma düğmesi.
class _PermissionNote extends StatelessWidget {
  const _PermissionNote();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PushService.instance,
    builder: (context, _) {
      if (PushService.instance.allowed) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tx(
                'Telefonun Kam\'ın bildirimlerine izin vermiyor.',
                'Your phone does not allow notifications from Kam.',
              ),
              style: const TextStyle(fontSize: 13, color: KamColors.ember),
            ),
            const SizedBox(height: 8),
            KamSmallButton(
              label: tx('İzin ver', 'Allow'),
              icon: Icons.notifications_active_outlined,
              onTap: PushService.instance.turnOn,
            ),
          ],
        ),
      );
    },
  );
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final String? hint;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: KamColors.bone,
                ),
              ),
              if (hint != null)
                Text(
                  hint!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: KamColors.boneDim,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        KamToggle(
          value: value,
          onChanged: onChanged,
          onLabel: L.of(context).toggleOn,
          offLabel: L.of(context).toggleOff,
          semanticLabel: label,
        ),
      ],
    ),
  );
}
