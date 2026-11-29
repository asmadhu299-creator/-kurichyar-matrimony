import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'watermarked_image.dart';
import 'fullscreen_image_viewer.dart';

/// 📸 Responsive Feed Photo Card Component
/// Renders full portrait and landscape photos on Public Hub / Guest Page
/// without cropping or cutting off edges/bottoms.
class ResponsiveFeedPhotoCard extends StatelessWidget {
  final String imageUrl;
  final Uint8List? imageBytes;
  final double maxHeight;
  final double minHeight;
  final BoxFit fit;
  final Alignment alignment;
  final VoidCallback? onTap;

  const ResponsiveFeedPhotoCard({
    super.key,
    required this.imageUrl,
    this.imageBytes,
    this.maxHeight = 380,
    this.minHeight = 200,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl.trim().isNotEmpty || (imageBytes != null && imageBytes!.isNotEmpty);
    if (!hasImage) return const SizedBox.shrink();

    final imageWidget = Container(
      width: double.infinity,
      constraints: BoxConstraints(
        maxHeight: maxHeight,
        minHeight: minHeight,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: WatermarkedImage(
        imageUrl: imageUrl,
        imageBytes: imageBytes,
        fit: fit,
        alignment: alignment,
        width: double.infinity,
        placeholderIcon: Icons.photo_library_outlined,
      ),
    );

    return GestureDetector(
      onTap: onTap ??
          () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => FullscreenImageViewer(
                  imageUrls: imageUrl.isNotEmpty ? [imageUrl] : const [],
                  imageBytes: imageBytes,
                ),
              ),
            );
          },
      child: imageWidget,
    );
  }
}
