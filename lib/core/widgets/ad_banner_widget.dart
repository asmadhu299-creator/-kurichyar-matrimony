import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/ad_status_service.dart';
import '../services/admob_service.dart';
import '../services/custom_ad_banner_loader.dart';
import '../utils/mock_data.dart';

class AdBannerWidget extends StatefulWidget {
  final String adUnitId;
  final AdSize size;
  final String? customBannerUrl;
  final String? redirectUrl;

  const AdBannerWidget({
    super.key,
    this.adUnitId = AdMobService.androidTestBannerAdUnitId,
    this.size = AdSize.banner,
    this.customBannerUrl,
    this.redirectUrl,
  });

  @override
  State<AdBannerWidget> createState() => _AdBannerWidgetState();
}

class _AdBannerWidgetState extends State<AdBannerWidget> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;
  bool _isPremium = false;
  String? _customBannerUrl;
  int _adLoadGeneration = 0;

  bool _isCurrentAd(Ad ad, int generation) =>
      mounted && generation == _adLoadGeneration && identical(ad, _bannerAd);

  @override
  void initState() {
    super.initState();
    _isPremium = AdStatusService.instance.isPremiumUser;
    if (!_isPremium && !kIsWeb) _loadAd();
    _loadCustomBanner();
  }

  Future<void> _loadCustomBanner() async {
    final direct = widget.customBannerUrl?.trim();
    if (direct != null && direct.isNotEmpty) {
      if (mounted) setState(() => _customBannerUrl = direct);
      return;
    }
    final url = await CustomAdBannerLoader.fetchCustomBannerUrl();
    if (mounted && url != null) setState(() => _customBannerUrl = url);
  }

  Future<void> _loadAd() async {
    final generation = ++_adLoadGeneration;
    final adFree = await AdStatusService.instance.isAdFree();
    if (!mounted || generation != _adLoadGeneration) return;
    if (adFree) {
      setState(() => _isPremium = true);
      return;
    }

    final initialized = await AdMobService.instance.ensureInitialized();
    if (!mounted || generation != _adLoadGeneration || !initialized) return;

    final effectiveAdUnitId = AdMobService.resolveBannerAdUnitId(widget.adUnitId);
    try {
      final ad = BannerAd(
        adUnitId: effectiveAdUnitId,
        request: const AdRequest(),
        size: widget.size,
        listener: BannerAdListener(
          onAdLoaded: (loadedAd) {
            if (kDebugMode) {
              debugPrint(
                '[AdBannerWidget] BannerAd loaded (adUnitId=$effectiveAdUnitId)',
              );
            }
            if (!_isCurrentAd(loadedAd, generation)) {
              loadedAd.dispose();
              return;
            }
            setState(() {
              _bannerAd = loadedAd as BannerAd;
              _isLoaded = true;
            });
          },
          onAdFailedToLoad: (ad, error) {
            if (kDebugMode) {
              debugPrint(
                '[AdBannerWidget] LoadAdError code=${error.code}, domain=${error.domain}, message=${error.message}, responseInfo=${error.responseInfo}, adUnitId=$effectiveAdUnitId',
              );
            }
            ad.dispose();
            if (_isCurrentAd(ad, generation)) {
              setState(() {
                _bannerAd = null;
                _isLoaded = false;
              });
            }
          },
          onAdImpression: (ad) {
            if (!_isCurrentAd(ad, generation)) return;
          },
          onPaidEvent: (ad, valueMicros, precision, currencyCode) {
            if (!_isCurrentAd(ad, generation)) return;
          },
        ),
      );
      _bannerAd = ad;
      await ad.load();
    } catch (e) {
      if (kDebugMode && !e.toString().contains('MissingPluginException')) {
        debugPrint('[AdBannerWidget] BannerAd init/load exception: $e');
      }
      if (mounted && generation == _adLoadGeneration) {
        setState(() {
          _bannerAd = null;
          _isLoaded = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _adLoadGeneration++;
    final ad = _bannerAd;
    _bannerAd = null;
    ad?.dispose();
    super.dispose();
  }

  Future<void> _handleClick() async {
    final uri = widget.redirectUrl != null ? Uri.tryParse(widget.redirectUrl!) : null;
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
    final me = MockData().currentUser;
    if (me != null && mounted) Navigator.pushNamed(context, '/subscriptions', arguments: me);
  }

  @override
  Widget build(BuildContext context) {
    if (_isPremium) return const SizedBox.shrink();
    if (!kIsWeb && _isLoaded && _bannerAd != null) {
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: _bannerAd!.size.width.toDouble(),
            height: _bannerAd!.size.height.toDouble(),
            child: AdWidget(ad: _bannerAd!),
          ),
        ),
      );
    }
    if (_customBannerUrl == null || _customBannerUrl!.isEmpty) return const SizedBox.shrink();
    return GestureDetector(
      onTap: _handleClick,
      child: Container(
        height: widget.size.height > 60 ? widget.size.height.toDouble() : 72,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
        child: Image.network(_customBannerUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
      ),
    );
  }
}
