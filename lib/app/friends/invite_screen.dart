import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kam_core/kam_core.dart'
    show
        TourPrize,
        inviteChaptersNeeded,
        inviteGift,
        inviteGiftStep,
        inviteRewards,
        inviteWindowDays;
import 'package:share_plus/share_plus.dart';

import '../l10n/tx.dart';
import '../ranking/ranking_screen.dart' show groupThousands;
import '../screens/chest_open.dart' show showPrizeFlow;
import '../screens/settings_screen.dart' show KamPage;
import '../server/game_server.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'friends_screen.dart' show KamFieldFrame, KamSmallButton;
import 'invite_service.dart';
import '../analytics/play_log.dart';

/// Arkadaş daveti (Murat 24 Ara): kodunu paylaş, davet kodu gir, sayılan
/// arkadaş arttıkça basamak ödüllerini al.
class InviteScreen extends StatefulWidget {
  const InviteScreen({super.key, @visibleForTesting this.demo});

  /// Testler: sunucudan okumak yerine gösterilecek bilgi.
  final InviteInfo? demo;

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const Seen('davet'),
      builder: (_) => const InviteScreen(),
    ),
  );

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  final _code = TextEditingController();
  late InviteInfo? _info = widget.demo;
  bool _failed = false;
  bool _sending = false;
  int? _claiming;

  @override
  void initState() {
    super.initState();
    if (_info == null) unawaited(_load());
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final info = await InviteService.load();
    if (!mounted) return;
    setState(() {
      _info = info ?? _info;
      _failed = info == null;
    });
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) {
      showParchmentNote(context, tx('Kod kopyalandı.', 'Code copied.'));
    }
  }

  Future<void> _share(BuildContext button, String code) async {
    final text = InviteService.shareText(code);
    // iPad paylaşım penceresini düğmenin yanında açar.
    final box = button.findRenderObject() as RenderBox?;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      // Paylaşım penceresi olmayan tarayıcı: metin panoya.
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) {
        showParchmentNote(
          this.context,
          tx('Davet mesajı kopyalandı.', 'Invite message copied.'),
        );
      }
    }
  }

  Future<void> _use() async {
    if (_sending || _code.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    final (info, error) = await InviteService.use(_code.text);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _info = info ?? _info;
    });
    showParchmentNote(
      context,
      error ??
          tx(
            '${info?.inviter} seni davet etti.',
            'You were invited by ${info?.inviter}.',
          ),
      warn: error != null,
    );
  }

  Future<void> _claim(int step) async {
    if (_claiming != null) return;
    setState(() => _claiming = step);
    final (prize, error) = step == inviteGiftStep
        ? await InviteService.gift()
        : await InviteService.claim(step);
    if (!mounted) return;
    setState(() => _claiming = null);
    if (prize == null) {
      showParchmentNote(context, error!, warn: true);
      return;
    }
    await showPrizeFlow(
      context,
      title: step == inviteGiftStep
          ? tx('Yoldaş hediyesi', 'Companion\'s gift')
          : tx('Davet ödülü', 'Invite reward'),
      prize: prize,
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    return KamPage(
      title: tx('Arkadaş davet et', 'Invite friends'),
      maxWidth: 600,
      children: [
        if (info == null)
          _failed
              ? _Panel(
                  title: tx('Bağlantı kurulamadı', 'Could not connect'),
                  children: [
                    KamButton(
                      label: tx('Yeniden dene', 'Try again'),
                      onPressed: _load,
                    ),
                  ],
                )
              : const Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(
                    child: CircularProgressIndicator(color: KamColors.gold),
                  ),
                )
        else ...[
          _codePanel(info),
          if (info.canUse || info.inviter != null) ...[
            const SizedBox(height: 14),
            ListenableBuilder(
              listenable: GameServer.instance,
              builder: (context, _) => _inviterPanel(info),
            ),
          ],
          const SizedBox(height: 14),
          ListenableBuilder(
            listenable: GameServer.instance,
            builder: (context, _) => _rewardPanel(info),
          ),
          const SizedBox(height: 14),
          _invitedPanel(info),
        ],
      ],
    );
  }

  Widget _codePanel(InviteInfo info) => _Panel(
    title: tx('Davet kodun', 'Your invite code'),
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                info.code,
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 32,
                  letterSpacing: 6,
                  color: KamColors.gold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          KamSmallButton(
            label: tx('Kopyala', 'Copy'),
            quiet: true,
            onTap: () => _copy(info.code),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Builder(
        builder: (button) => KamButton(
          label: tx('Paylaş', 'Share'),
          icon: Icons.share,
          onPressed: () => _share(button, info.code),
        ),
      ),
      const SizedBox(height: 8),
      _Hint(
        tx(
          'Arkadaşın kodunu ilk $inviteWindowDays gün içinde bu ekrana yazar. Önsözün '
              '$inviteChaptersNeeded bölümünü bitirip hesabını bağlayınca '
              'davetin sayılır.',
          'Your friend enters your code on this screen within their first $inviteWindowDays '
              'days. The invite counts once they finish the '
              '$inviteChaptersNeeded prologue chapters and link their account.',
        ),
      ),
    ],
  );

  Widget _inviterPanel(InviteInfo info) => _Panel(
    title: tx('Seni kim davet etti?', 'Who invited you?'),
    children: [
      _giftLine(info),
      if (info.inviter != null)
        Text(
          info.inviter!,
          textAlign: TextAlign.center,
          style: _bold.copyWith(fontSize: 16),
        )
      else
        Row(
          children: [
            Expanded(
              child: KamFieldFrame(
                child: TextField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _use(),
                  autocorrect: false,
                  maxLength: 6,
                  cursorColor: KamColors.gold,
                  style: _bold,
                  decoration: InputDecoration(
                    hintText: tx('Davet kodu', 'Invite code'),
                    hintStyle: const TextStyle(
                      fontFamily: KamFonts.title,
                      color: KamColors.boneDim,
                    ),
                    counterText: '',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _sending
                ? const _Busy()
                : KamSmallButton(label: tx('Gir', 'Enter'), onTap: _use),
          ],
        ),
    ],
  );

  /// Davet edilenin hediyesi: kodu girip önsözü bitirince alınır.
  Widget _giftLine(InviteInfo info) {
    final data = GameServer.instance.data;
    final chapters = data.storyDone.clamp(0, inviteChaptersNeeded);
    final claimed = data.inviteClaimed.contains(inviteGiftStep);
    return Column(
      children: [
        _Line(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tx('Yoldaş hediyesi', 'Companion\'s gift'),
                      style: _bold,
                    ),
                    const SizedBox(height: 4),
                    const _PrizeItems(inviteGift),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (claimed)
                Icon(
                  Icons.check,
                  color: KamColors.gold,
                  semanticLabel: tx('Alındı', 'Claimed'),
                )
              else if (_claiming == inviteGiftStep)
                const _Busy()
              else if (info.inviter != null && chapters >= inviteChaptersNeeded)
                KamSmallButton(
                  label: tx('Al', 'Claim'),
                  onTap: () => _claim(inviteGiftStep),
                )
              else
                Text(
                  tx(
                    'Önsöz $chapters/$inviteChaptersNeeded',
                    'Prologue $chapters/$inviteChaptersNeeded',
                  ),
                  style: _bold.copyWith(fontSize: 12, color: KamColors.boneDim),
                ),
            ],
          ),
        ),
        if (!claimed) ...[
          _Hint(
            tx(
              'Arkadaşının kodunu gir, önsözü bitirince hediyeni al: '
                  '${inviteGift.shards} parça istediğin bir kahramanı açar.',
              'Enter your friend\'s code and claim your gift after the '
                  'prologue: ${inviteGift.shards} shards unlock any hero you '
                  'want.',
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _rewardPanel(InviteInfo info) {
    final claimed = GameServer.instance.data.inviteClaimed;
    final next = inviteRewards.keys.where((s) => s > info.count).firstOrNull;
    return _Panel(
      title: tx('Davet ödülleri', 'Invite rewards'),
      children: [
        Text(
          next == null
              ? tx(
                  '${info.count} arkadaşın sayıldı',
                  '${info.count} friends counted',
                )
              : tx(
                  'Sayılan arkadaş: ${info.count} / $next',
                  'Friends counted: ${info.count} / $next',
                ),
          textAlign: TextAlign.center,
          style: _bold,
        ),
        const SizedBox(height: 6),
        KamMeter(
          value: next == null ? 1 : info.count / next,
          color: KamColors.ember,
          height: 10,
        ),
        const SizedBox(height: 10),
        for (final MapEntry(key: step, value: prize) in inviteRewards.entries)
          _Line(
            child: Row(
              children: [
                SizedBox(
                  width: 38,
                  child: Text('$step', style: _bold.copyWith(fontSize: 17)),
                ),
                Expanded(child: _PrizeItems(prize)),
                const SizedBox(width: 8),
                if (claimed.contains(step))
                  Icon(
                    Icons.check,
                    color: KamColors.gold,
                    semanticLabel: tx('Alındı', 'Claimed'),
                  )
                else if (_claiming == step)
                  const _Busy()
                else if (info.count >= step)
                  KamSmallButton(
                    label: tx('Al', 'Claim'),
                    onTap: () => _claim(step),
                  ),
              ],
            ),
          ),
        _Hint(
          tx(
            'Parçalar seçmelidir: istediğin kahramanın parçası olur.',
            'Shards are your choice: they become shards of any hero you want.',
          ),
        ),
      ],
    );
  }

  Widget _invitedPanel(InviteInfo info) => _Panel(
    title: tx('Davet ettiklerin', 'Friends you invited'),
    children: [
      if (info.invited.isEmpty)
        _Hint(
          tx('Henüz kodunu giren yok.', 'No one has entered your code yet.'),
        ),
      for (final p in info.invited)
        _Line(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _bold,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                p.counted
                    ? tx('Sayıldı', 'Counted')
                    : p.chapters < inviteChaptersNeeded
                    ? tx(
                        'Önsöz ${p.chapters}/$inviteChaptersNeeded',
                        'Prologue ${p.chapters}/$inviteChaptersNeeded',
                      )
                    : tx('Hesabını bağlamadı', 'Account not linked'),
                style: _bold.copyWith(
                  fontSize: 12,
                  color: p.counted ? KamColors.gold : KamColors.boneDim,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

const _bold = TextStyle(
  fontFamily: KamFonts.title,
  fontWeight: FontWeight.w700,
  fontSize: 14,
  color: KamColors.bone,
);

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => KamPanel(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [SectionTitle(title), ...children],
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 48),
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0x22000000),
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: KamColors.bronze.withValues(alpha: 0.25)),
    ),
    child: child,
  );
}

class _PrizeItems extends StatelessWidget {
  const _PrizeItems(this.prize);

  final TourPrize prize;

  @override
  Widget build(BuildContext context) {
    Widget item(UiAsset asset, IconData icon, int n) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SlotIcon(asset, icon, size: 20),
        const SizedBox(width: 4),
        Text(groupThousands(n), style: _bold.copyWith(color: KamColors.gold)),
      ],
    );
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        if (prize.crystals > 0)
          item(UiAsset.iconCrystal, Icons.diamond, prize.crystals),
        if (prize.akce > 0)
          item(UiAsset.iconAkce, Icons.monetization_on, prize.akce),
        if (prize.shards > 0)
          item(UiAsset.iconShard, Icons.extension, prize.shards),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: const TextStyle(fontSize: 12, color: KamColors.boneDim),
  );
}

class _Busy extends StatelessWidget {
  const _Busy();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(8),
    child: SizedBox.square(
      dimension: 18,
      child: CircularProgressIndicator(strokeWidth: 2, color: KamColors.gold),
    ),
  );
}
