/// Hediye kodu ve hesap bağlama ödülü (Murat 24 Ara). Kodları ve ödülleri
/// sunucu tutar (supabase/functions/game/gifts.ts).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kam_core/kam_core.dart' show TourPrize, linkPrize;

import '../l10n/tx.dart';
import '../screens/chest_open.dart';
import '../server/game_server.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';

/// iOS uygulamasında kod girişi yok: App Store 3.1.1, içeriği mağaza dışı
/// kodla açan uygulamaları reddediyor.
bool get giftCodesAvailable =>
    kIsWeb || defaultTargetPlatform != TargetPlatform.iOS;

String giftCodeError(String code) => switch (code) {
  'bad_code' => tx('Böyle bir kod yok.', 'That code does not exist.'),
  'used' => tx('Bu kodu zaten kullandın.', 'You already used this code.'),
  'expired' => tx('Bu kodun süresi doldu.', 'This code has expired.'),
  'finished' => tx('Bu kod tükendi.', 'This code has run out.'),
  'too_many' => tx(
    'Çok fazla yanlış kod girdin. Biraz sonra yeniden dene.',
    'Too many wrong codes. Try again later.',
  ),
  'network' => tx('Bağlantı kurulamadı.', 'Could not connect.'),
  _ => tx(
    'Kod şu an kullanılamıyor. Biraz sonra yeniden dene.',
    'The code cannot be used right now. Try again later.',
  ),
};

/// Kodu sorar, sunucuda kullanır ve ödülü gösterir.
Future<void> redeemGiftCode(BuildContext context) async {
  final ctrl = TextEditingController();
  final use = await showParchmentDialog<bool>(
    context,
    title: tx('Hediye kodu', 'Gift code'),
    message: tx(
      'Videolarımızda ve duyurularımızda paylaştığımız kodu yaz.',
      'Enter a code from our videos or announcements.',
    ),
    content: Padding(
      padding: const EdgeInsets.only(top: 14),
      child: TextField(
        controller: ctrl,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        textAlign: TextAlign.center,
        textCapitalization: TextCapitalization.characters,
        inputFormatters: [LengthLimitingTextInputFormatter(40)],
      ),
    ),
    actions: [
      ParchmentAction(tx('Vazgeç', 'Cancel'), false),
      ParchmentAction(tx('Kullan', 'Redeem'), true, primary: true),
    ],
  );
  final code = ctrl.text.trim();
  if (use != true || code.isEmpty) return;
  final r = await GameServer.instance.call('code_redeem', {'code': code});
  if (!context.mounted) return;
  if (!r.ok) {
    return showParchmentNote(context, giftCodeError(r.error!), warn: true);
  }
  await _show(context, tx('Hediyen', 'Your gift'), r);
}

/// Hesap bağlı ama ödülü alınmamış mı.
bool linkRewardWaiting({required bool linked}) {
  final s = GameServer.instance;
  return linked && s.ready && !s.data.linkRewarded;
}

/// Bağlama ödülünü alır ve gösterir.
Future<void> claimLinkReward(BuildContext context) async {
  final r = await GameServer.instance.call('link_reward');
  if (!context.mounted) return;
  if (!r.ok) {
    return showParchmentNote(
      context,
      r.error == 'claimed'
          ? tx('Bu ödülü zaten aldın.', 'You already claimed this reward.')
          : tx(
              'Ödül alınamadı. Biraz sonra yeniden dene.',
              'Could not claim the reward. Try again later.',
            ),
      warn: true,
    );
  }
  await _show(context, tx('Bağlama ödülü', 'Linking reward'), r);
}

/// Bağlama ödülünün kısa adı ("100 kristal").
String get linkRewardText => [
  if (linkPrize.crystals > 0)
    tx('${linkPrize.crystals} kristal', '${linkPrize.crystals} crystals'),
  if (linkPrize.akce > 0) '${kamNum(linkPrize.akce)} akçe',
].join(' + ');

/// Hesap bağlama düğmesinin üzerindeki ödül: simge ve miktar.
class LinkRewardTag extends StatelessWidget {
  const LinkRewardTag({super.key});

  @override
  Widget build(BuildContext context) {
    Widget item(UiAsset asset, IconData icon, int amount) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SlotIcon(asset, icon, size: 20),
        const SizedBox(width: 4),
        Text(
          '+${kamNum(amount)}',
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: KamColors.gold,
          ),
        ),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: KamColors.gold.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            if (linkPrize.crystals > 0)
              item(UiAsset.iconCrystal, Icons.diamond, linkPrize.crystals),
            if (linkPrize.akce > 0)
              item(UiAsset.iconAkce, Icons.monetization_on, linkPrize.akce),
          ],
        ),
      ),
    );
  }
}

Future<void> _show(BuildContext context, String title, GameReply r) =>
    showPrizeFlow(
      context,
      title: title,
      prize: TourPrize.fromJson(
        Map<String, Object?>.from(r.result['prize'] as Map? ?? const {}),
      ),
      opened: r.opened,
    );

/// Profildeki "Hediye kodu" düğmesi.
class GiftCodePanel extends StatefulWidget {
  const GiftCodePanel({super.key});

  @override
  State<GiftCodePanel> createState() => _GiftCodePanelState();
}

class _GiftCodePanelState extends State<GiftCodePanel> {
  bool _busy = false;

  Future<void> _redeem() async {
    setState(() => _busy = true);
    try {
      await redeemGiftCode(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => KamPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(context.tx('Hediye kodu', 'Gift code')),
        KamButton(
          label: context.tx('Kod gir', 'Enter code'),
          icon: Icons.card_giftcard,
          asset: UiAsset.chestEvent,
          busy: _busy,
          onPressed: _busy ? null : _redeem,
        ),
      ],
    ),
  );
}
