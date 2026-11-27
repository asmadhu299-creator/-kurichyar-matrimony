import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../security/window_security_service.dart';
import '../utils/photo_helper.dart';

class FullscreenImageViewer extends StatefulWidget {
  final List<String> imageUrls;
  final List<Uint8List?>? imageBytesList;
  final Uint8List? imageBytes;
  final int initialIndex;

  const FullscreenImageViewer({
    super.key,
    required this.imageUrls,
    this.imageBytesList,
    this.imageBytes,
    this.initialIndex = 0,
  });

  @override
  State<FullscreenImageViewer> createState() => _FullscreenImageViewerState();
}

class _FullscreenImageViewerState extends State<FullscreenImageViewer> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);

    // Strictly ensure FLAG_SECURE is active during fullscreen viewing
    WindowSecurityService.enableSecureScreen();
  }

  @override
  void dispose() {
    _pageController.dispose();
    WindowSecurityService.reapplyCurrentUserSecurity();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.imageUrls.isNotEmpty ? widget.imageUrls.length : 1;
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.4),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '${_currentIndex + 1} / $count',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: count,
        onPageChanged: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        itemBuilder: (context, index) {
          final rawUrl = (index < widget.imageUrls.length) ? widget.imageUrls[index] : '';
          final cleanUrl = rawUrl.trim().replaceAll('"', '').replaceAll("'", '');
          final effectiveUrl = resolveGsUrl(cleanUrl);

          Uint8List? bytes;
          if (widget.imageBytesList != null && index < widget.imageBytesList!.length) {
            bytes = widget.imageBytesList![index];
          } else if (widget.imageBytes != null && index == 0) {
            bytes = widget.imageBytes;
          }
          if (bytes == null && effectiveUrl.isNotEmpty) {
            bytes = tryDecodeBase64(effectiveUrl);
          }

          Widget content;
          if (bytes != null && bytes.isNotEmpty) {
            content = Image.memory(
              bytes,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Image.asset(
                'assets/images/default_avatar.png',
                fit: BoxFit.contain,
              ),
            );
          } else if (effectiveUrl.startsWith('assets/')) {
            content = Image.asset(
              effectiveUrl,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Image.asset(
                'assets/images/default_avatar.png',
                fit: BoxFit.contain,
              ),
            );
          } else if (effectiveUrl.startsWith('http://') ||
              effectiveUrl.startsWith('https://') ||
              effectiveUrl.startsWith('blob:')) {
            content = CachedNetworkImage(
              imageUrl: effectiveUrl,
              fit: BoxFit.contain,
              placeholder: (context, url) =>
                  const CircularProgressIndicator(color: Colors.white),
              errorWidget: (context, url, error) {
                return Image.network(
                  effectiveUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.broken_image,
                    color: Colors.white,
                    size: 48,
                  ),
                );
              },
            );
          } else {
            content = Image.asset(
              'assets/images/default_avatar.png',
              fit: BoxFit.contain,
            );
          }

          return InteractiveViewer(
            minScale: 0.5,
            maxScale: 4.0,
            child: Center(child: content),
          );
        },
      ),
    );
  }
}
