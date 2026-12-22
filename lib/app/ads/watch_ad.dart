import 'package:flutter/widgets.dart';

import '../l10n/tx.dart';
import '../widgets/parchment.dart';
import 'ads.dart';

/// Ödüllü reklamı oynatır; sonuna kadar izlendiyse true. İzlenmediyse ya da
/// reklam yoksa nedenini söyler.
Future<bool> watchRewardedAd(BuildContext context) async {
  final r = await Ads.instance.rewarded(context);
  if (r == AdResult.earned) return true;
  if (context.mounted) {
    showParchmentNote(
      context,
      r == AdResult.skipped
          ? tx(
              'Ödül için reklamı sonuna kadar izlemelisin.',
              'Watch the whole ad to get the reward.',
            )
          : tx(
              'Şu an gösterilecek reklam yok. Biraz sonra yeniden dene.',
              'No ad is available right now. Try again a little later.',
            ),
      warn: true,
    );
  }
  return false;
}
