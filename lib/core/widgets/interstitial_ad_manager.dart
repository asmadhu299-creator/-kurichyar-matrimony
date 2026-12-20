import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../services/ad_frequency_controller.dart';
import '../services/ad_status_service.dart';
import '../services/admob_service.dart';

class InterstitialAdManager {
  static final InterstitialAdManager _instance =
      InterstitialAdManager._internal();
  factory InterstitialAdManager() => _instance;
  InterstitialAdManager._internal();

  InterstitialAd? _interstitialAd;
  bool _isAdLoaded = false;

  void loadAd() {
    if (kIsWeb) return;
    final isPremiumUser = AdStatusService.instance.isPremiumUser;
    if (isPremiumUser) {
      _interstitialAd?.dispose();
      _interstitialAd = null;
      _isAdLoaded = false;
      return;
    }

    final adUnitId = AdMobService.resolveInterstitialAdUnitId();
    if (adUnitId.isEmpty) {
      debugPrint(
          '[InterstitialAdManager] Release AdMob interstitial unit ID is not configured.');
      return;
    }

    InterstitialAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          debugPrint('Interstitial ad loaded.');
          _interstitialAd = ad;
          _isAdLoaded = true;

          _interstitialAd?.fullScreenContentCallback =
              FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) {
              ad.dispose();
              _interstitialAd = null;
              _isAdLoaded = false;
              // Preload the next ad
              loadAd();
            },
            onAdFailedToShowFullScreenContent: (ad, error) {
              ad.dispose();
              _interstitialAd = null;
              _isAdLoaded = false;
              loadAd();
            },
          );
        },
        onAdFailedToLoad: (error) {
          debugPrint('Interstitial ad failed to load: $error');
          _interstitialAd = null;
          _isAdLoaded = false;
        },
      ),
    );
  }

  /// Shows the interstitial ad if loaded and the user is on the Free Tier.
  /// Always executes the [onComplete] callback after the ad is dismissed or immediately if no ad is shown.
  void showAdIfAvailable({required VoidCallback onComplete}) {
    if (kIsWeb) {
      onComplete();
      return;
    }
    final isPremiumUser = AdStatusService.instance.isPremiumUser;
    if (isPremiumUser || !AdFrequencyController().shouldShowAd) {
      onComplete();
      return;
    }

    if (_isAdLoaded && _interstitialAd != null) {
      bool callbackFired = false;
      void finish() {
        if (!callbackFired) {
          callbackFired = true;
          AdFrequencyController().recordAdShown();
          _interstitialAd?.dispose();
          _interstitialAd = null;
          _isAdLoaded = false;
          onComplete();
          loadAd();
        }
      }

      _interstitialAd?.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (ad) => finish(),
        onAdFailedToShowFullScreenContent: (ad, error) => finish(),
      );

      try {
        _interstitialAd?.show();
      } catch (e) {
        debugPrint('[InterstitialAdManager] Show error: $e');
        finish();
      }
      return;
    }

    final adUnitId = AdMobService.resolveInterstitialAdUnitId();
    if (adUnitId.isEmpty) {
      onComplete();
      return;
    }

    // Ad not loaded yet — attempt on-demand load with 3-second timeout
    bool loadFinished = false;
    void finishOnDemand() {
      if (!loadFinished) {
        loadFinished = true;
        onComplete();
      }
    }

    InterstitialAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          if (loadFinished) {
            ad.dispose();
            return;
          }
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (a) {
              a.dispose();
              finishOnDemand();
              loadAd();
            },
            onAdFailedToShowFullScreenContent: (a, err) {
              a.dispose();
              finishOnDemand();
              loadAd();
            },
          );
          try {
            ad.show();
          } catch (_) {
            finishOnDemand();
          }
        },
        onAdFailedToLoad: (err) {
          debugPrint('[InterstitialAdManager] On-demand load error: $err');
          finishOnDemand();
        },
      ),
    );

    Future.delayed(const Duration(seconds: 3), () {
      finishOnDemand();
    });
  }
}
