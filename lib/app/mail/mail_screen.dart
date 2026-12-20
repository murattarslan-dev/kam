import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../screens/profile_screen.dart' show PlayerProfileScreen;
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'mail_service.dart';

/// Posta kutusunun sekmeleri.
enum MailFilter { all, purchases, pvp, oba }

extension on MailFilter {
  bool accepts(MailItem m) => switch (this) {
    MailFilter.all => true,
    MailFilter.purchases => m.kind == MailKind.purchase,
    MailFilter.pvp => m.kind == MailKind.pvp,
    MailFilter.oba => m.kind == MailKind.oba,
  };
}

/// Posta ekranı (Murat 20 Ara): satın alımlar, PvP raporları, oba mesajları
/// (obalar gelince) ve duyurular tek kutuda. Postaya dokununca açılır ve
/// okundu sayılır; PvP raporundan rakibin profiline gidilir. Sola kaydırınca
/// silinir.
class MailScreen extends StatefulWidget {
  const MailScreen({super.key});

  @override
  State<MailScreen> createState() => _MailScreenState();
}

class _MailScreenState extends State<MailScreen> {
  MailFilter _filter = MailFilter.all;
  int? _open;

  @override
  void initState() {
    super.initState();
    unawaited(MailService.refresh());
  }

  void _toggle(MailItem m) {
    setState(() => _open = _open == m.id ? null : m.id);
    unawaited(MailService.markRead([m.id]));
  }

  Future<void> _delete(MailItem m) async {
    final l = L.of(context);
    final ok = await MailService.delete(m.id);
    if (!mounted) return;
    showParchmentNote(context, ok ? l.mailDeleted : l.mailOffline, warn: !ok);
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(kamUpper(context, l.mailTitle)),
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: KamIconButton(
            asset: UiAsset.iconBack,
            icon: Icons.arrow_back,
            tooltip: l.back,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        actions: [
          ValueListenableBuilder<int>(
            valueListenable: MailService.unread,
            builder: (context, n, _) => n == 0
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.all(8),
                    child: _IconAction(
                      icon: Icons.done_all,
                      tooltip: l.mailReadAll,
                      onPressed: () => unawaited(MailService.markAllRead()),
                    ),
                  ),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const KamBackdrop(
            asset: UiAsset.profileBackground,
            glow: Alignment(0, 0.9),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x660A0705), Color(0xCC0A0705)],
                stops: [0.1, 0.6],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  children: [
                    _FilterBar(
                      value: _filter,
                      onChanged: (f) => setState(() => _filter = f),
                    ),
                    const OrhunStrip(size: 12, opacity: 0.45),
                    Expanded(
                      child: ValueListenableBuilder<List<MailItem>>(
                        valueListenable: MailService.items,
                        builder: (context, all, _) {
                          final list = all.where(_filter.accepts).toList();
                          if (list.isEmpty) {
                            return _EmptyNote(
                              _filter == MailFilter.oba
                                  ? l.mailObaSoon
                                  : MailService.available.value
                                  ? l.mailEmpty
                                  : l.mailOffline,
                            );
                          }
                          return ListView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                            itemCount: list.length,
                            itemBuilder: (context, i) {
                              final m = list[i];
                              return Dismissible(
                                key: ValueKey('mail-${m.id}'),
                                direction: DismissDirection.endToStart,
                                background: const _DeleteBackground(),
                                confirmDismiss: (_) async {
                                  await _delete(m);
                                  return false;
                                },
                                child: _MailCard(
                                  mail: m,
                                  open: _open == m.id,
                                  onTap: () => _toggle(m),
                                  onDelete: () => _delete(m),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.value, required this.onChanged});

  final MailFilter value;
  final ValueChanged<MailFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    String label(MailFilter f) => switch (f) {
      MailFilter.all => l.mailAll,
      MailFilter.purchases => l.mailPurchases,
      MailFilter.pvp => l.mailPvp,
      MailFilter.oba => l.mailOba,
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Row(
        children: [
          for (final f in MailFilter.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _FilterChip(
                label: label(f),
                selected: f == value,
                onTap: () => onChanged(f),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? const Color(0xE62A1E15) : const Color(0x99120D09),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? KamColors.gold : KamColors.bronzeDark,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: selected ? KamColors.gold : KamColors.boneDim,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: KamColors.boneDim),
      ),
    ),
  );
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  @override
  Widget build(BuildContext context) => Container(
    alignment: Alignment.centerRight,
    padding: const EdgeInsets.only(right: 20),
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(
      color: KamColors.kilimRed.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(8),
    ),
    child: const Icon(Icons.delete_outline, color: KamColors.bone),
  );
}

/// Postanın başlığı, kısa metni ve ikonu (TR/EN).
(String, String, IconData, Color) mailText(L l, MailItem m) {
  switch (m.kind) {
    case MailKind.purchase:
      final store = switch (m.store) {
        'google' => 'Google Play',
        'apple' => 'App Store',
        _ => m.store,
      };
      return (
        l.mailPurchaseTitle,
        l.mailPurchaseBody(m.productId, store),
        Icons.diamond_outlined,
        KamColors.gold,
      );
    case MailKind.pvp:
      final title = switch ((m.outcome, m.isChallenge)) {
        (MailOutcome.desync, _) => l.mailDesync,
        (MailOutcome.win, true) => l.mailChallengeWin,
        (MailOutcome.loss, true) => l.mailChallengeLoss,
        (MailOutcome.draw, true) => l.mailChallengeDraw,
        (MailOutcome.win, false) => l.mailFriendlyWin,
        (MailOutcome.loss, false) => l.mailFriendlyLoss,
        (MailOutcome.draw, false) => l.mailFriendlyDraw,
      };
      final color = switch (m.outcome) {
        MailOutcome.win => KamColors.jade,
        MailOutcome.loss => KamColors.kilimRed,
        _ => KamColors.boneDim,
      };
      return (
        title,
        l.mailPvpBody(m.opponentName, m.moves),
        Icons.sports_kabaddi,
        color,
      );
    case MailKind.oba:
      return (
        m.title ?? l.mailObaTitle,
        m.body ?? '',
        Icons.holiday_village_outlined,
        KamColors.ochre,
      );
    case MailKind.system:
      return (
        m.title ?? l.mailSystemTitle,
        m.body ?? '',
        Icons.campaign_outlined,
        KamColors.ember,
      );
  }
}

String _when(BuildContext context, DateTime t) {
  final now = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final hm = '${two(t.hour)}:${two(t.minute)}';
  if (t.year == now.year && t.month == now.month && t.day == now.day) {
    return hm;
  }
  return '${two(t.day)}.${two(t.month)}.${t.year} $hm';
}

class _MailCard extends StatelessWidget {
  const _MailCard({
    required this.mail,
    required this.open,
    required this.onTap,
    required this.onDelete,
  });

  final MailItem mail;
  final bool open;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final m = mail;
    final (title, body, icon, color) = mailText(l, m);
    final san = m.kind == MailKind.pvp ? m.sanDelta : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: m.unread ? const Color(0xE62A1E15) : const Color(0xCC120D09),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: m.unread ? KamColors.bronze : KamColors.bronzeDark,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 26, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: KamFonts.title,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: m.unread ? KamColors.gold : KamColors.bone,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          body,
                          maxLines: open ? 6 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: KamColors.boneDim,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _when(context, m.at),
                        style: const TextStyle(
                          fontSize: 11,
                          color: KamColors.boneDim,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (san != null)
                        Text(
                          l.mailSan(san > 0 ? '+$san' : '$san'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: san >= 0
                                ? KamColors.jade
                                : KamColors.kilimRed,
                          ),
                        )
                      else if (m.unread)
                        Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            color: KamColors.ember,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              if (open) ...[
                if (m.kind == MailKind.pvp &&
                    m.outcome == MailOutcome.desync) ...[
                  const SizedBox(height: 8),
                  Text(
                    l.mailDesyncNote,
                    style: const TextStyle(
                      fontSize: 12,
                      color: KamColors.boneDim,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (m.kind == MailKind.pvp && m.opponentId != null) ...[
                      Flexible(
                        child: KamButton(
                          label: l.mailOpenProfile,
                          kind: KamButtonKind.secondary,
                          onPressed: () => PlayerProfileScreen.open(
                            context,
                            playerId: m.opponentId!,
                            name: m.opponentName,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    _IconAction(
                      icon: Icons.delete_outline,
                      tooltip: l.mailDelete,
                      onPressed: onDelete,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Bronz çerçeveli Material ikonlu küçük düğme (okundu say, sil): bu
/// eylemlerin ikon görseli yok.
class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        onTap: onPressed,
        child: SizedBox.square(
          dimension: 40,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AssetOr(
                UiAsset.buttonIcon,
                fit: BoxFit.contain,
                fallback: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xCC120D09),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: KamColors.bronze, width: 1.5),
                  ),
                ),
              ),
              Center(child: Icon(icon, size: 22, color: KamColors.gold)),
            ],
          ),
        ),
      ),
    ),
  );
}
