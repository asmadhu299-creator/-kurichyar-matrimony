import 'dart:math';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/website_ads_reader_service.dart';

class AdminCustomAdWidget extends StatefulWidget {
  const AdminCustomAdWidget({super.key});

  @override
  State<AdminCustomAdWidget> createState() => _AdminCustomAdWidgetState();
}

class _AdminCustomAdWidgetState extends State<AdminCustomAdWidget> {
  VideoPlayerController? _controller;
  AdminWebsiteAd? _ad;
  bool _isLoading = true;
  bool _videoReady = false;

  @override
  void initState() {
    super.initState();
    _fetchRandomAd();
  }

  Future<void> _fetchRandomAd() async {
    try {
      final allAds = await WebsiteAdsReaderService.instance.loadAds(
        activeOnly: true,
      );
      final candidates =
          allAds.where((a) => a.mediaUrl.isNotEmpty && a.showInAppNotice).toList();

      if (candidates.isEmpty) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      final randomAd = candidates[Random().nextInt(candidates.length)];
      if (!mounted) return;
      setState(() => _ad = randomAd);

      if (randomAd.isVideo) {
        await _initializeVideoPlayer(randomAd.mediaUrl);
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint('Error fetching custom ad: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _initializeVideoPlayer(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    _controller = VideoPlayerController.networkUrl(uri);
    try {
      await _controller!.initialize();
      _controller!.setVolume(0);
      _controller!.setLooping(true);
      _controller!.play();
      _videoReady = _controller!.value.isInitialized;
    } catch (e) {
      debugPrint('Error initializing video ad: $e');
      _videoReady = false;
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    final redirect = _ad?.redirectUrl.trim() ?? '';
    if (redirect.isEmpty) return;
    final url = Uri.tryParse(redirect);
    if (url != null && await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox(
        height: 180,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final ad = _ad;
    if (ad == null || ad.mediaUrl.isEmpty) {
      return const SizedBox.shrink();
    }
    if (ad.isVideo && (_controller == null || !_videoReady)) {
      return const SizedBox.shrink();
    }

    return GestureDetector(
      onTap: ad.redirectUrl.isNotEmpty ? _handleTap : null,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        clipBehavior: Clip.antiAlias,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: Colors.amber.shade100,
              child: Row(
                children: [
                  Icon(Icons.campaign, size: 16, color: Colors.amber.shade900),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      ad.sponsorName.isNotEmpty ? ad.sponsorName : 'Sponsored',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (ad.isVideo && _controller != null && _videoReady)
              AspectRatio(
                aspectRatio: _controller!.value.aspectRatio > 0
                    ? _controller!.value.aspectRatio
                    : 16 / 9,
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    VideoPlayer(_controller!),
                    VideoProgressIndicator(_controller!, allowScrubbing: false),
                  ],
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: Image.network(
                  ad.mediaUrl,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            if (ad.title.isNotEmpty || ad.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (ad.title.isNotEmpty)
                      Text(
                        ad.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    if (ad.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        ad.description,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            if (ad.redirectUrl.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                color: Colors.blue.shade50,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        ad.ctaText.isNotEmpty ? ad.ctaText : 'Learn More',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                    ),
                    const Icon(Icons.open_in_new, size: 16, color: Colors.blue),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
