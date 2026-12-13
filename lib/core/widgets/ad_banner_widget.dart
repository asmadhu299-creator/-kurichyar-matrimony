import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/ad_status_service.dart';
import '../services/custom_ad_banner_loader.dart';
import '../utils/mock_data.dart';

class AdBannerWidget extends StatefulWidget {
  final String adUnitId;
  final AdSize size;
  final String? customBannerUrl;
  final String? redirectUrl;

  const AdBannerWidget({
    super.key,
    this.adUnitId = 'ca-app-pub-3940256099942544/6300978111',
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

  void _loadAd() {
    try {
      _bannerAd = BannerAd(
        adUnitId: widget.adUnitId,
        request: const AdRequest(),
        size: widget.size,
        listener: BannerAdListener(
          onAdLoaded: (_) { if (mounted) setState(() => _isLoaded = true); },
          onAdFailedToLoad: (ad, _) { ad.dispose(); if (mounted) setState(() => _bannerAd = null); },
        ),
      )..load();
    } catch (_) {}
  }

  @override
  void dispose() { _bannerAd?.dispose(); super.dispose(); }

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
      return SizedBox(width: _bannerAd!.size.width.toDouble(), height: _bannerAd!.size.height.toDouble(), child: AdWidget(ad: _bannerAd!));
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
