import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../services/custom_ad_banner_loader.dart';
import '../utils/mock_data.dart';

class NativeAdCard extends StatefulWidget {
  final bool isStatusLayout;
  const NativeAdCard({super.key, this.isStatusLayout = false});

  @override
  State<NativeAdCard> createState() => _NativeAdCardState();
}

class _NativeAdCardState extends State<NativeAdCard> {
  NativeAd? _nativeAd;
  bool _isAdLoaded = false;
  String? _customBannerUrl;
  static const String _adUnitId = 'ca-app-pub-3940256099942544/2247696110';

  @override
  void initState() {
    super.initState();
    if (!(MockData().currentUser?.isPremium ?? false)) {
      if (!kIsWeb) _loadAd();
      _loadCustomAd();
    }
  }

  Future<void> _loadCustomAd() async {
    final url = await CustomAdBannerLoader.fetchCustomBannerUrl(includeCoinSlots: false);
    if (mounted && url != null) setState(() => _customBannerUrl = url);
  }

  void _loadAd() {
    try {
      _nativeAd = NativeAd(
        adUnitId: _adUnitId,
        request: const AdRequest(),
        nativeTemplateStyle: NativeTemplateStyle(
          templateType: widget.isStatusLayout ? TemplateType.medium : TemplateType.small,
          mainBackgroundColor: Colors.white,
          cornerRadius: 16.0,
        ),
        listener: NativeAdListener(
          onAdLoaded: (ad) { if (mounted) setState(() { _nativeAd = ad as NativeAd; _isAdLoaded = true; }); },
          onAdFailedToLoad: (ad, _) { ad.dispose(); if (mounted) setState(() { _nativeAd = null; _isAdLoaded = false; }); },
        ),
      )..load();
    } catch (_) {}
  }

  @override
  void dispose() { _nativeAd?.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: MockData(),
      builder: (_, __) {
        if (MockData().currentUser?.isPremium ?? false) return const SizedBox.shrink();
        if (!kIsWeb && _isAdLoaded && _nativeAd != null) {
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.amber.shade200, width: 1.5),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: widget.isStatusLayout ? 320 : 120, maxWidth: 400, maxHeight: widget.isStatusLayout ? 400 : 150),
              child: AdWidget(ad: _nativeAd!),
            ),
          );
        }
        if (_customBannerUrl == null || _customBannerUrl!.isEmpty) return const SizedBox.shrink();
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          clipBehavior: Clip.antiAlias,
          child: Image.network(_customBannerUrl!, height: widget.isStatusLayout ? 180 : 100, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        );
      },
    );
  }
}
