import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdMobService {
  AdMobService._();
  static final AdMobService instance = AdMobService._();

  // Official Google Mobile Ads Test Banner Ad Unit IDs
  static const String androidTestBannerAdUnitId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String iosTestBannerAdUnitId =
      'ca-app-pub-3940256099942544/2934735716';
  static const String androidTestNativeAdUnitId =
      'ca-app-pub-3940256099942544/2247696110';
  static const String iosTestNativeAdUnitId =
      'ca-app-pub-3940256099942544/3986624511';
  static const String androidTestInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String androidTestAppOpenAdUnitId =
      'ca-app-pub-3940256099942544/9257395921';
  static const String androidTestRewardedAdUnitId =
      'ca-app-pub-3940256099942544/5224354917';
  static const String iosTestRewardedAdUnitId =
      'ca-app-pub-3940256099942544/1712485313';

  static const String _androidBannerAdUnitId =
      String.fromEnvironment('ADMOB_ANDROID_BANNER_ID');
  static const String _iosBannerAdUnitId =
      String.fromEnvironment('ADMOB_IOS_BANNER_ID');
  static const String _androidNativeAdUnitId =
      String.fromEnvironment('ADMOB_ANDROID_NATIVE_ID');
  static const String _iosNativeAdUnitId =
      String.fromEnvironment('ADMOB_IOS_NATIVE_ID');
  static const String _androidInterstitialAdUnitId =
      String.fromEnvironment('ADMOB_ANDROID_INTERSTITIAL_ID');
  static const String _iosInterstitialAdUnitId =
      String.fromEnvironment('ADMOB_IOS_INTERSTITIAL_ID');
  static const String _androidAppOpenAdUnitId =
      String.fromEnvironment('ADMOB_ANDROID_APP_OPEN_ID');
  static const String _iosAppOpenAdUnitId =
      String.fromEnvironment('ADMOB_IOS_APP_OPEN_ID');
  static const String _androidRewardedAdUnitId =
      String.fromEnvironment('ADMOB_ANDROID_REWARDED_ID');
  static const String _iosRewardedAdUnitId =
      String.fromEnvironment('ADMOB_IOS_REWARDED_ID');

  RewardedAd? _rewardedAd;
  bool _isRewardedAdReady = false;
  bool _isInitialized = false;
  Future<bool>? _initFuture;
  bool get isRewardedAdReady => _isRewardedAdReady;

  static bool get isSupportedMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static String resolveBannerAdUnitId(String? requestedAdUnitId) {
    final testId = defaultTargetPlatform == TargetPlatform.iOS
        ? iosTestBannerAdUnitId
        : androidTestBannerAdUnitId;
    if (kDebugMode) {
      return testId;
    }
    final clean = (requestedAdUnitId ?? '').trim();
    if (clean.isNotEmpty &&
        clean != androidTestBannerAdUnitId &&
        clean != iosTestBannerAdUnitId) {
      return clean;
    }
    return defaultTargetPlatform == TargetPlatform.iOS
        ? _iosBannerAdUnitId
        : _androidBannerAdUnitId;
  }

  static String resolveNativeAdUnitId(String? requestedAdUnitId) {
    final testId = defaultTargetPlatform == TargetPlatform.iOS
        ? iosTestNativeAdUnitId
        : androidTestNativeAdUnitId;
    if (kDebugMode) {
      return testId;
    }
    final clean = (requestedAdUnitId ?? '').trim();
    if (clean.isNotEmpty &&
        clean != androidTestNativeAdUnitId &&
        clean != iosTestNativeAdUnitId) {
      return clean;
    }
    return defaultTargetPlatform == TargetPlatform.iOS
        ? _iosNativeAdUnitId
        : _androidNativeAdUnitId;
  }

  static String resolveInterstitialAdUnitId() => _resolvePlatformId(
        androidTestInterstitialAdUnitId,
        String.fromEnvironment('ADMOB_IOS_TEST_INTERSTITIAL_ID',
            defaultValue: 'ca-app-pub-3940256099942544/4411468910'),
        _androidInterstitialAdUnitId,
        _iosInterstitialAdUnitId,
      );

  static String resolveAppOpenAdUnitId() => _resolvePlatformId(
        androidTestAppOpenAdUnitId,
        String.fromEnvironment('ADMOB_IOS_TEST_APP_OPEN_ID',
            defaultValue: 'ca-app-pub-3940256099942544/5575463023'),
        _androidAppOpenAdUnitId,
        _iosAppOpenAdUnitId,
      );

  static String resolveRewardedAdUnitId() => _resolvePlatformId(
        androidTestRewardedAdUnitId,
        iosTestRewardedAdUnitId,
        _androidRewardedAdUnitId,
        _iosRewardedAdUnitId,
      );

  static String _resolvePlatformId(String androidTest, String iosTest,
      String androidRelease, String iosRelease) {
    if (kDebugMode) {
      return defaultTargetPlatform == TargetPlatform.iOS
          ? iosTest
          : androidTest;
    }
    return defaultTargetPlatform == TargetPlatform.iOS
        ? iosRelease
        : androidRelease;
  }

  /// Ensures `MobileAds.instance.initialize()` runs cleanly at most once.
  Future<bool> ensureInitialized() async {
    if (_isInitialized) return true;
    if (!isSupportedMobilePlatform) return false;
    _initFuture ??= () async {
      try {
        final status = await MobileAds.instance.initialize();
        if (kDebugMode) {
          debugPrint(
            '[AdMobService] MobileAds.initialize completed: ${status.adapterStatuses}',
          );
        }
        _isInitialized = true;
        return true;
      } catch (e) {
        if (kDebugMode && !e.toString().contains('MissingPluginException')) {
          debugPrint('[AdMobService] MobileAds.initialize failed: $e');
        }
        _initFuture = null;
        return false;
      }
    }();
    return _initFuture!;
  }

  // Test Rewarded Ad Unit ID
  static const String testRewardedAdUnitId = androidTestRewardedAdUnitId;

  void loadRewardedAd({String? adUnitId}) {
    if (kIsWeb) {
      _isRewardedAdReady = true;
      return;
    }

    final effectiveAdUnitId = adUnitId ?? resolveRewardedAdUnitId();
    if (effectiveAdUnitId.isEmpty) {
      _isRewardedAdReady = false;
      return;
    }

    try {
      RewardedAd.load(
        adUnitId: effectiveAdUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _rewardedAd = ad;
            _isRewardedAdReady = true;
            debugPrint('Rewarded ad loaded successfully.');
          },
          onAdFailedToLoad: (error) {
            debugPrint(
              'Rewarded ad failed to load: code=${error.code}, domain=${error.domain}, message=${error.message}',
            );
            _isRewardedAdReady = false;
            _rewardedAd = null;
          },
        ),
      );
    } catch (e) {
      debugPrint('AdMob load error: $e');
      _isRewardedAdReady = false;
    }
  }

  void showRewardedAd({
    required VoidCallback onUserEarnedReward,
    VoidCallback? onAdDismissed,
  }) {
    if (kIsWeb || _rewardedAd == null || !_isRewardedAdReady) {
      // Fallback for web or unready ad
      onUserEarnedReward();
      onAdDismissed?.call();
      loadRewardedAd();
      return;
    }

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewardedAd = null;
        _isRewardedAdReady = false;
        loadRewardedAd();
        onAdDismissed?.call();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Failed to show rewarded ad: $error');
        ad.dispose();
        _rewardedAd = null;
        _isRewardedAdReady = false;
        onUserEarnedReward();
        onAdDismissed?.call();
        loadRewardedAd();
      },
    );

    _rewardedAd!.show(
      onUserEarnedReward: (AdWithoutView ad, RewardItem reward) {
        debugPrint('User earned reward: ${reward.amount} ${reward.type}');
        onUserEarnedReward();
      },
    );
  }
}
