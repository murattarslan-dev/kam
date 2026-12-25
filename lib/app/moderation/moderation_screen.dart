import 'dart:async';

import 'package:flutter/material.dart';

import '../chat/stickers.dart' show chatPreview;
import '../friends/friends_screen.dart' show CountBadge;
import '../l10n/tx.dart';
import '../profile/player_avatar.dart';
import '../screens/profile_screen.dart' show PlayerProfileScreen;
import '../screens/settings_screen.dart' show KamPage;
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_tabs.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'moderation.dart';

/// Sohbet ekranının üstünde, yalnız denetçide: açık şikâyet sayısıyla.
class ModerationButton extends StatelessWidget {
  const ModerationButton({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Moderation.instance,
    builder: (context, _) {
      final m = Moderation.instance;
      if (!m.isModerator) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            KamIconButton(
              asset: UiAsset.iconReport,
              icon: Icons.flag,
              tooltip: tx('Şikâyetler', 'Reports'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ModerationScreen(),
                ),
              ),
            ),
            if (m.openCount > 0)
              Positioned(
                top: 2,
                right: -4,
                child: IgnorePointer(child: CountBadge(m.openCount)),
              ),
          ],
        ),
      );
    },
  );
}

/// Süre seçtirip oyuncuyu susturur.
Future<void> askMute(
  BuildContext context, {
  required String playerId,
  required String name,
}) async {
  final length = await showParchmentDialog<MuteLength>(
    context,
    title: tx('$name susturulsun mu?', 'Mute $name?'),
    message: tx(
      'Genel, boy ve özel sohbete yazamaz. Oynamaya devam eder.',
      'They cannot write in general, clan or private chat. They can keep '
          'playing.',
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final l in MuteLength.values)
          Builder(
            builder: (ctx) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: KamFrame(
                onTap: () => Navigator.of(ctx).pop(l),
                semanticLabel: l.label,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Text(
                  l.label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: KamColors.bone,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
    actions: [ParchmentAction(tx('Vazgeç', 'Cancel'), null)],
  );
  if (length == null || !context.mounted) return;
  final ok = await Moderation.instance.mute(playerId, length);
  if (!context.mounted) return;
  showParchmentNote(
    context,
    ok
        ? tx('$name susturuldu.', '$name was muted.')
        : tx('Susturulamadı.', 'Could not mute.'),
    warn: !ok,
  );
}

/// Şikâyetler ve susturulanlar (Murat 25 Ara). Yalnız denetçi görür.
class ModerationScreen extends StatefulWidget {
  const ModerationScreen({super.key});

  @override
  State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> {
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final ok = await Moderation.instance.refresh();
    if (mounted) setState(() => _failed = !ok);
  }

  Future<void> _run(Future<bool> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await job();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      showParchmentNote(
        context,
        tx('Bağlantı kurulamadı.', 'Could not connect.'),
        warn: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Moderation.instance,
    builder: (context, _) {
      final m = Moderation.instance;
      return KamPage(
        title: tx('Şikâyetler', 'Reports'),
        children: [
          if (m.reported.isEmpty)
            KamPanel(
              child: Text(
                m.loaded
                    ? tx('Bekleyen şikâyet yok.', 'No open reports.')
                    : _failed
                    ? tx('Bağlantı kurulamadı.', 'Could not connect.')
                    : tx('Yükleniyor…', 'Loading…'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: KamColors.bone),
              ),
            ),
          for (final p in m.reported)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ReportedCard(
                player: p,
                onMute: _busy
                    ? null
                    : () =>
                          askMute(context, playerId: p.playerId, name: p.name),
                onDismiss: _busy
                    ? null
                    : () => _run(() => m.dismiss(p.playerId)),
              ),
            ),
          if (m.muted.isNotEmpty) ...[
            const SizedBox(height: 8),
            KamPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionTitle(tx('Susturulanlar', 'Muted players')),
                  for (final x in m.muted)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: _PlayerName(
                              id: x.playerId,
                              name: x.name,
                              under: isForever(x.until)
                                  ? tx('Süresiz', 'Permanent')
                                  : tx(
                                      '${muteEnd(x.until)} tarihine kadar',
                                      'Until ${muteEnd(x.until)}',
                                    ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          KamSmallButton(
                            label: tx('Kaldır', 'Unmute'),
                            onTap: _busy
                                ? null
                                : () => _run(() => m.unmute(x.playerId)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _ReportedCard extends StatelessWidget {
  const _ReportedCard({
    required this.player,
    required this.onMute,
    required this.onDismiss,
  });

  final ReportedPlayer player;
  final VoidCallback? onMute;
  final VoidCallback? onDismiss;

  static String _where(String w) => switch (w) {
    'genel' => tx('Genel sohbet', 'General chat'),
    'boy' => tx('Boy sohbeti', 'Clan chat'),
    'ozel' => tx('Özel mesaj', 'Private message'),
    _ => tx('Profil', 'Profile'),
  };

  @override
  Widget build(BuildContext context) => KamPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PlayerName(
          id: player.playerId,
          name: player.name,
          under: tx(
            '${player.reports.length} şikâyet',
            player.reports.length == 1
                ? '1 report'
                : '${player.reports.length} reports',
          ),
        ),
        for (final r in player.reports)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${r.reason.label} · ${_where(r.where)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: KamColors.ember,
                  ),
                ),
                if (r.message != null)
                  Text(
                    '"${chatPreview(r.message!)}"',
                    style: const TextStyle(fontSize: 14, color: KamColors.bone),
                  ),
                Text(
                  tx(
                    '${muteEnd(r.at)}, şikâyet eden: ${r.byName}',
                    '${muteEnd(r.at)}, reported by ${r.byName}',
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    color: KamColors.boneDim,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            KamSmallButton(
              label: tx('Bir şey yok, kapat', 'Dismiss'),
              primary: false,
              onTap: onDismiss,
            ),
            KamSmallButton(
              label: tx('Sustur', 'Mute'),
              icon: Icons.volume_off,
              onTap: onMute,
            ),
          ],
        ),
      ],
    ),
  );
}

/// Avatar, ad ve altında kısa bilgi; dokununca profil.
class _PlayerName extends StatelessWidget {
  const _PlayerName({
    required this.id,
    required this.name,
    required this.under,
  });

  final String id;
  final String name;
  final String under;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => PlayerProfileScreen.open(context, playerId: id, name: name),
    child: Row(
      children: [
        PlayerAvatar(playerId: id, name: name, size: 38),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: KamColors.gold,
                ),
              ),
              Text(
                under,
                style: const TextStyle(fontSize: 12, color: KamColors.boneDim),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
