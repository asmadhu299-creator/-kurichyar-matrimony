import 'package:flutter/foundation.dart';
import 'rewarded_ad_manager.dart';

/// Backward-compatible wrapper delegating to RewardedAdManager.
class RewardedAdService {
  static final RewardedAdService instance = RewardedAdService._();
  RewardedAdService._();

  void loadAd() => RewardedAdManager.instance.preload();

  bool get isAdReady => RewardedAdManager.instance.isReady;

  void showAdIfAvailable({
    required VoidCallback onRewardEarned,
    required VoidCallback onAdFailed,
  }) {
    RewardedAdManager.instance.showIfReady(
      onRewardEarned: onRewardEarned,
      onComplete: (earned) {
        if (!earned) onAdFailed();
      },
    );
  }

  void showAdIfAvailableWithResult({
    required VoidCallback onRewardEarned,
    required void Function(bool) onComplete,
  }) {
    RewardedAdManager.instance.showIfReady(
      onRewardEarned: onRewardEarned,
      onComplete: onComplete,
    );
  }
}
