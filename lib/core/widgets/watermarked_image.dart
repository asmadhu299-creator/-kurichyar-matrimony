import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../utils/failed_image_cache_helper.dart';
import '../utils/photo_helper.dart';

/// Anti-Screenshot Watermarked Image Widget with lattice overlay.
/// Prevents CORS retry loops on Flutter Web by displaying a clean placeholder on load error.
class WatermarkedImage extends StatelessWidget {
  final String imageUrl;
  final Uint8List? imageBytes;
  final double? height;
  final double? width;
  final BoxFit fit;
  final String watermarkText;
  final String? viewerId;
  final BoxConstraints? constraints;
  final bool showGridLattice;
  final bool isGuestBlur;
  final bool isPhotoLocked;
  final Alignment alignment;
  final IconData placeholderIcon;

  const WatermarkedImage({
    super.key,
    required this.imageUrl,
    this.imageBytes,
    this.height,
    this.width = double.infinity,
    this.fit = BoxFit.cover,
    this.watermarkText = 'KURICHIYAR MATRIMONY',
    this.viewerId,
    this.constraints,
    this.showGridLattice = true,
    this.isGuestBlur = false,
    this.isPhotoLocked = false,
    this.alignment = Alignment.center,
    this.placeholderIcon = Icons.person,
  });

  static void clearWebImageCache() {
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      CachedNetworkImage.evictFromCache('');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final effectiveConstraints = constraints ??
        (height != null ? BoxConstraints.tightFor(height: height) : const BoxConstraints());

    final label = viewerId != null && viewerId!.isNotEmpty
        ? '$watermarkText • ID: ${viewerId!.substring(0, viewerId!.length > 8 ? 8 : viewerId!.length)}'
        : watermarkText;

    final url = resolveGsUrl(imageUrl.trim().replaceAll('"', '').replaceAll("'", ''));

    final placeholder = Container(
      color: Colors.grey.shade200,
      child: Center(
        child: Icon(
          placeholderIcon,
          size: (height != null && height! < 100) ? 32 : 48,
          color: Colors.grey.shade400,
        ),
      ),
    );

    final bytes = imageBytes ??
        (url.isNotEmpty && !url.startsWith('http') && !url.startsWith('assets/')
            ? tryDecodeBase64(url)
            : null);

    Widget content;
    if (bytes != null && bytes.isNotEmpty) {
      content = Image.memory(
        bytes,
        fit: fit,
        alignment: alignment,
        errorBuilder: (_, __, ___) => placeholder,
      );
    } else if (url.isEmpty || FailedImageCacheHelper.isUrlFailed(url)) {
      content = placeholder;
    } else if (url.startsWith('assets/')) {
      content = Image.asset(
        url,
        fit: fit,
        alignment: alignment,
        errorBuilder: (_, __, ___) => placeholder,
      );
    } else if (kIsWeb) {
      content = Image.network(
        url,
        fit: fit,
        alignment: alignment,
        errorBuilder: (_, __, ___) {
          FailedImageCacheHelper.markUrlFailed(url);
          return placeholder;
        },
      );
    } else {
      content = CachedNetworkImage(
        imageUrl: url,
        fit: fit,
        alignment: alignment,
        placeholder: (_, __) => Container(
          color: Colors.grey.shade100,
          child: const Center(
            child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        ),
        errorWidget: (_, __, ___) {
          FailedImageCacheHelper.markUrlFailed(url);
          return placeholder;
        },
      );
    }

    if (isGuestBlur || isPhotoLocked) {
      content = ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: content,
      );
    }

    final isBounded = height != null || (constraints != null && constraints!.hasBoundedHeight);

    return Container(
      constraints: effectiveConstraints,
      width: width,
      child: Stack(
        fit: isBounded ? StackFit.expand : StackFit.loose,
        children: [
          content,
          Positioned.fill(
            child: IgnorePointer(
              child: showGridLattice ? _buildLattice(label) : _buildSingleOverlay(label),
            ),
          ),
          if (isPhotoLocked)
            Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.70),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white30),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'അനുമതി ആവശ്യമുള്ള ചിത്രം',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLattice(String label) {
    return Wrap(
      spacing: 24,
      runSpacing: 32,
      alignment: WrapAlignment.center,
      runAlignment: WrapAlignment.center,
      children: List.generate(
        8,
        (_) => Transform.rotate(
          angle: -0.4,
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.25),
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
              shadows: const [Shadow(color: Colors.black26, blurRadius: 2)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSingleOverlay(String label) {
    return Center(
      child: Transform.rotate(
        angle: -0.5,
        child: Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.35),
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.8,
            shadows: const [Shadow(color: Colors.black45, blurRadius: 4)],
          ),
        ),
      ),
    );
  }
}
