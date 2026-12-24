import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_backend_api.dart';

/// Şimdilik yalnız Android (iOS sürümü ayrı planlanacak).
AdBackend? createAdBackend() =>
    defaultTargetPlatform == TargetPlatform.android ? AdMobBackend() : null;

/// Reklam birimi derlemeden gelir (yalnız Play sürümü, play-store.yml).
/// Verilmezse Google'ın deneme birimi kullanılır: gerçek reklam göstermez,
/// para kazandırmaz, hesabı riske atmaz.
const _rewardedUnit = String.fromEnvironment(
  'ADMOB_REWARDED',
  defaultValue: 'ca-app-pub-3940256099942544/5224354917',
);

class AdMobBackend implements AdBackend {
  @override
  Future<bool> start() async {
    await _consent();
    if (!await ConsentInformation.instance.canRequestAds()) return false;
    // Hedef kitle 13 yaş ve üstü: yetişkin içerikli reklam gösterilmez.
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(maxAdContentRating: MaxAdContentRating.t),
    );
    await MobileAds.instance.initialize();
    return true;
  }

  Future<void> _consent() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((e) {
          if (e != null) debugPrint('Reklam izni: ${e.message}');
          if (!done.isCompleted) done.complete();
        });
      },
      (e) {
        debugPrint('Reklam izni: ${e.message}');
        if (!done.isCompleted) done.complete();
      },
    );
    return done.future;
  }

  @override
  Future<bool?> showRewarded(BuildContext context) async {
    final loaded = Completer<RewardedAd?>();
    await RewardedAd.load(
      adUnitId: _rewardedUnit,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: loaded.complete,
        onAdFailedToLoad: (e) {
          debugPrint('Ödüllü reklam: $e');
          loaded.complete(null);
        },
      ),
    );
    final ad = await loaded.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        // Geç gelen reklam kullanılmadan bırakılır.
        unawaited(loaded.future.then((ad) => ad?.dispose()));
        return null;
      },
    );
    if (ad == null) return null;
    final closed = Completer<bool?>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        closed.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (ad, e) {
        ad.dispose();
        closed.complete(null);
      },
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    return closed.future;
  }

  @override
  Future<bool> needsPrivacyOptions() async =>
      await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
      PrivacyOptionsRequirementStatus.required;

  @override
  Future<void> showPrivacyOptions() =>
      ConsentForm.showPrivacyOptionsForm((_) {});
}
