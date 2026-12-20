import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'ad_status_service.dart';
import 'admob_service.dart';

/// Manages pre-loading, caching, and displaying Rewarded Ads with instant availability.
class RewardedAdManager {
  static final RewardedAdManager instance = RewardedAdManager._();
  RewardedAdManager._();

  RewardedAd? _cachedAd;
  bool _isLoading = false;
  bool _isShowing = false;

  bool get isReady => _cachedAd != null;

  void preload() {
    if (kIsWeb || AdStatusService.instance.isPremiumUser) return;
    if (_cachedAd != null || _isLoading) return;

    final adUnitId = AdMobService.resolveRewardedAdUnitId();
    if (adUnitId.isEmpty) {
      debugPrint(
          '[RewardedAdManager] Release AdMob rewarded unit ID is not configured.');
      return;
    }

    _isLoading = true;
    bool timeoutTriggered = false;

    Future.delayed(const Duration(seconds: 3), () {
      if (_isLoading && _cachedAd == null) {
        timeoutTriggered = true;
        _isLoading = false;
      }
    });

    RewardedAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          if (timeoutTriggered) {
            ad.dispose();
            return;
          }
          debugPrint(
              '[RewardedAdManager] Ad pre-loaded and cached successfully.');
          _cachedAd = ad;
          _isLoading = false;
        },
        onAdFailedToLoad: (error) {
          debugPrint('[RewardedAdManager] Failed to load ad: $error');
          _isLoading = false;
          _cachedAd = null;
        },
      ),
    );
  }

  void showIfReady({
    required VoidCallback onRewardEarned,
    required void Function(bool earnedReward) onComplete,
  }) {
    if (kIsWeb || AdStatusService.instance.isPremiumUser) {
      onRewardEarned();
      onComplete(true);
      return;
    }

    if (_cachedAd != null && !_isShowing) {
      final ad = _cachedAd!;
      _cachedAd = null;
      _isShowing = true;

      ad.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (dismissedAd) {
          dismissedAd.dispose();
          _isShowing = false;
          preload();
          onComplete(
              true); // Automatically trigger compatibility check and result on close/skip
        },
        onAdFailedToShowFullScreenContent: (failedAd, error) {
          debugPrint('[RewardedAdManager] Failed to show ad: $error');
          failedAd.dispose();
          _isShowing = false;
          preload();
          onComplete(true);
        },
      );

      try {
        ad.show(
          onUserEarnedReward: (AdWithoutView adView, RewardItem rewardItem) {
            debugPrint(
                '[RewardedAdManager] User earned reward: ${rewardItem.amount}');
            onRewardEarned();
          },
        );
      } catch (e) {
        debugPrint('[RewardedAdManager] Exception showing ad: $e');
        _isShowing = false;
        preload();
        onComplete(true);
      }
      return;
    }

    // If no ad ready yet, do not wait — preload in background and proceed immediately
    preload();
    onComplete(true);
  }
}
