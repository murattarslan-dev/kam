import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_backend_api.dart';

/// Şimdilik yalnız Android (iOS sürümü ayrı planlanacak).
AdBackend? createAdBackend() =>
    defaultTargetPlatform == TargetPlatform.android ? AdMobBackend() : null;

/// Reklam birimleri derlemeden gelir. Verilmezse Google'ın deneme birimleri
/// kullanılır: gerçek reklam göstermez, para kazandırmaz, hesabı riske atmaz.
const _rewardedUnit = String.fromEnvironment(
  'ADMOB_REWARDED',
  defaultValue: 'ca-app-pub-3940256099942544/5224354917',
);
const _interstitialUnit = String.fromEnvironment(
  'ADMOB_INTERSTITIAL',
  defaultValue: 'ca-app-pub-3940256099942544/1033173712',
);

class AdMobBackend implements AdBackend {
  InterstitialAd? _interstitial;
  bool _loading = false;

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
  Future<bool?> showRewarded() async {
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
  void loadInterstitial() {
    if (_loading || _interstitial != null) return;
    _loading = true;
    InterstitialAd.load(
      adUnitId: _interstitialUnit,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loading = false;
          _interstitial = ad;
        },
        onAdFailedToLoad: (e) {
          _loading = false;
          debugPrint('Bölüm arası reklam: $e');
        },
      ),
    );
  }

  @override
  Future<bool> showInterstitial() async {
    final ad = _interstitial;
    if (ad == null) return false;
    _interstitial = null;
    final closed = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        closed.complete(true);
      },
      onAdFailedToShowFullScreenContent: (ad, e) {
        ad.dispose();
        closed.complete(false);
      },
    );
    await ad.show();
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
