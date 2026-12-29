import 'dart:async';

import 'package:flutter/material.dart';

import 'package:kam_core/kam_core.dart'
    show TourPlace, crystalPackById, stickerSetById;

import '../screens/crystal_shop.dart';
import '../events/event_service.dart' show tourPlaceLabel;
import '../oba/oba_mail.dart';
import '../audio/sfx.dart';
import '../l10n/gen/app_localizations.dart';
import '../screens/chest_open.dart' show showPrizeFlow;
import '../screens/profile_screen.dart' show PlayerProfileScreen;
import '../server/game_server.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import '../widgets/parchment.dart';
import 'mail_service.dart';
import '../l10n/tx.dart';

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

  bool _claiming = false;

  Future<void> _claim(MailItem m) async {
    if (_claiming) return;
    setState(() => _claiming = true);
    final error = m.claimed ? null : await MailService.claim(m.id);
    if (!mounted) return;
    setState(() => _claiming = false);
    if (error != null) {
      return showParchmentNote(
        context,
        error == 'claimed'
            ? tx('Bu ödülü zaten aldın.', 'You already claimed this reward.')
            : tx('Bağlantı kurulamadı.', 'Could not connect.'),
        warn: true,
      );
    }
    await showPrizeFlow(
      context,
      // Elle yazılan postada kendi başlığı; turnuva ödülünde genel ad.
      title: m.note('title') ?? tx('Turnuva ödülü', 'Tournament reward'),
      // Alınmış ödülde yalnız yarım kalan parça seçimi kalır.
      prize: m.claimed ? null : m.prize,
    );
    if (mounted) setState(() {});
  }

  Future<void> _delete(MailItem m) async {
    final l = L.of(context);
    if (m.prizeWaiting) {
      return showParchmentNote(
        context,
        tx('Önce ödülünü al.', 'Claim your reward first.'),
        warn: true,
      );
    }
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
          child: const KamBackButton(),
        ),
        actions: [
          ValueListenableBuilder<int>(
            valueListenable: MailService.unread,
            builder: (context, n, _) => n == 0
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.all(8),
                    child: KamIconButton(
                      asset: UiAsset.iconReadAll,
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
                                  ? tx(
                                      'Boy postası yok. Boy haberleri, davetler '
                                          've satılan teklifler burada görünür.',
                                      'No clan mail. Clan news, invites '
                                          'and sold offers show up here.',
                                    )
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
                                  onClaim: _claiming ? null : () => _claim(m),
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
  Widget build(BuildContext context) => KamFrame(
    selected: selected,
    semanticLabel: label,
    padding: const EdgeInsets.fromLTRB(14, 7, 14, 7),
    onTap: () {
      Sfx.instance.play(SfxSound.tiklama);
      onTap();
    },
    child: Text(
      label,
      style: TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        fontSize: 13,
        color: selected ? KamColors.gold : KamColors.bone,
      ),
    ),
  );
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
    child: const SlotIcon(
      UiAsset.iconDelete,
      Icons.delete_outline,
      size: 28,
      color: KamColors.bone,
    ),
  );
}

/// Postanın başlığı, kısa metni, ikonu ve vurgu rengi (TR/EN).
(String, String, UiAsset, IconData, Color) mailText(L l, MailItem m) {
  switch (m.kind) {
    case MailKind.purchase:
      final store = switch (m.store) {
        'google' => 'Google Play',
        'apple' => 'App Store',
        _ => m.store,
      };
      return (
        l.mailPurchaseTitle,
        l.mailPurchaseBody(switch (crystalPackById[m.productId]) {
          final p? => crystalPackName(p),
          null => m.productId,
        }, store),
        UiAsset.iconCrystal,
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
        MailOutcome.win => KamColors.gold,
        MailOutcome.loss => KamColors.ember,
        _ => KamColors.bone,
      };
      return (
        title,
        l.mailPvpBody(m.opponentName, m.moves),
        UiAsset.iconPvp,
        Icons.sports_kabaddi,
        color,
      );
    case MailKind.oba:
      final (title, body) = obaMailText(l, m.data);
      return (
        title,
        body,
        UiAsset.iconOba,
        Icons.holiday_village_outlined,
        KamColors.bone,
      );
    case MailKind.system:
      if (m.prize != null && m.note('title') != null) {
        return (
          m.note('title')!,
          '${m.note('body') ?? ''} ${_prizeItems(m)}'.trim(),
          UiAsset.iconAnnounce,
          Icons.campaign_outlined,
          KamColors.gold,
        );
      }
      if (m.prize != null) {
        return (
          tx('Turnuva ödülün geldi', 'Your tournament reward is here'),
          _prizeText(m),
          UiAsset.trophyGold,
          Icons.emoji_events,
          KamColors.gold,
        );
      }
      return (
        m.title ?? l.mailSystemTitle,
        m.body ?? '',
        UiAsset.iconAnnounce,
        Icons.campaign_outlined,
        KamColors.bone,
      );
  }
}

/// Ödül postasının metni: turnuva, bitirdiği yer ve ödüller.
String _prizeText(MailItem m) {
  final names = m.data['name'];
  final event = names is Map
      ? tx('${names['tr'] ?? ''}', '${names['en'] ?? names['tr'] ?? ''}')
      : tx('Turnuva', 'Tournament');
  final place = switch (m.place) {
    TourPlace.league ||
    TourPlace.joined ||
    null => tx('${m.rank}. oldun', 'you finished #${m.rank}'),
    final p => tourPlaceLabel(p),
  };
  return '$event: $place. ${_prizeItems(m)}';
}

/// "Ödülün: 10 kristal, 500 akçe."
String _prizeItems(MailItem m) {
  final p = m.prize!;
  final set = stickerSetById[p.sticker];
  final items = [
    if (p.crystals > 0) tx('${p.crystals} kristal', '${p.crystals} crystals'),
    if (p.akce > 0) '${kamNum(p.akce)} ${tx('akçe', 'akçe')}',
    if (p.shards > 0)
      tx('${p.shards} seçmeli parça', '${p.shards} shards of your choice'),
    if (set != null) tx('çıkartma seti', 'sticker set'),
  ].join(', ');
  final state = m.claimed ? tx('Alındı', 'Claimed') : tx('Ödülün', 'Reward');
  return '$state: $items.';
}

String _when(DateTime t) {
  final now = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final hm = '${two(t.hour)}:${two(t.minute)}';
  if (t.year == now.year && t.month == now.month && t.day == now.day) {
    return hm;
  }
  return '${two(t.day)}.${two(t.month)}.${t.year}\n$hm';
}

/// Bir posta: savaş ekranının deri paneli (sohbet balonuyla aynı), solda
/// türünün ikonu, sağda zaman ve okunmamışsa kırmızı mum mühür. Açılınca
/// tam metin ve eylemler.
class _MailCard extends StatelessWidget {
  const _MailCard({
    required this.mail,
    required this.open,
    required this.onTap,
    required this.onDelete,
    required this.onClaim,
  });

  final MailItem mail;
  final bool open;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback? onClaim;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final m = mail;
    final (title, body, asset, icon, color) = mailText(l, m);
    final san = m.kind == MailKind.pvp ? m.sanDelta : null;
    // Kısa metinler Cinzel, uzun duyuru/oba metni açıkken NotoSans.
    final longBody =
        open && (m.kind == MailKind.oba || m.kind == MailKind.system);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SlotIcon(asset, icon, size: 34, color: KamColors.gold),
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
                      color: m.unread ? color : KamColors.boneDim,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    maxLines: open ? 8 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: longBody ? KamFonts.body : KamFonts.title,
                      fontSize: longBody ? 13 : 12,
                      height: longBody ? 1.35 : null,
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
                  _when(m.at),
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontSize: 11,
                    color: KamColors.boneDim,
                  ),
                ),
                const SizedBox(height: 4),
                if (san != null)
                  Text(
                    l.mailSan(san > 0 ? '+$san' : '$san'),
                    style: TextStyle(
                      fontFamily: KamFonts.title,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: san >= 0 ? KamColors.gold : KamColors.ember,
                    ),
                  ),
                if (m.unread)
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: _UnreadSeal(),
                  ),
              ],
            ),
          ],
        ),
        if (open) ...[
          if (m.kind == MailKind.pvp && m.outcome == MailOutcome.desync) ...[
            const SizedBox(height: 8),
            Text(
              l.mailDesyncNote,
              style: const TextStyle(fontSize: 12, color: KamColors.boneDim),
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
              if (m.prizeWaiting ||
                  (m.prize != null &&
                      m.prize!.shards > 0 &&
                      GameServer.instance.data.chestChoice > 0)) ...[
                Flexible(
                  child: KamButton(
                    label: m.prizeWaiting
                        ? tx('Ödülü al', 'Claim')
                        : tx('Parçanı seç', 'Pick your shards'),
                    onPressed: onClaim,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (!m.prizeWaiting)
                KamIconButton(
                  asset: UiAsset.iconDelete,
                  icon: Icons.delete_outline,
                  tooltip: l.mailDelete,
                  onPressed: onDelete,
                ),
            ],
          ),
        ],
      ],
    );
    final Widget framed = UiAssets.instance.has(UiAsset.battlePanel)
        ? NineSlice(
            UiAsset.battlePanel,
            scale: 8,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 13),
              child: content,
            ),
          )
        : DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xE61B140F),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: KamColors.bronze),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: content,
            ),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        label: title,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Sfx.instance.play(SfxSound.tiklama);
            onTap();
          },
          // Okunmuş posta biraz söner: yeni olanlar öne çıksın.
          child: Opacity(opacity: m.unread || open ? 1 : 0.8, child: framed),
        ),
      ),
    );
  }
}

/// Okunmamış postadaki kırmızı mum mühür (görsel yoksa köz noktası).
class _UnreadSeal extends StatelessWidget {
  const _UnreadSeal();

  @override
  Widget build(BuildContext context) => AssetOr(
    UiAsset.mailSeal,
    width: 22,
    height: 22,
    fit: BoxFit.contain,
    fallback: Container(
      width: 10,
      height: 10,
      decoration: const BoxDecoration(
        color: KamColors.ember,
        shape: BoxShape.circle,
      ),
    ),
  );
}
