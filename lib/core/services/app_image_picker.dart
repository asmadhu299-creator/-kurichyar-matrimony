import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'guest_permission_service.dart';
import 'image_compression_service.dart';

/// Centralized ImagePicker helper configured with optimized dimensions & JPEG compression pipeline:
/// - Automatically processes picked images via [ImageCompressionService]
/// - Guarantees output format is JPEG (.jpg) and file size <= 1 MB (1024 KB)
class AppImagePicker {
  static final ImagePicker _picker = ImagePicker();
  static ImagePicker get instance => _picker;

  /// Returns true when the guest login/register modal should block picking media.
  static bool shouldBlockGuestUpload({
    required bool hasContext,
    required bool bypassGuestRestriction,
    bool? isGuestOverride,
  }) {
    if (bypassGuestRestriction || !hasContext) return false;
    return isGuestOverride ?? GuestPermissionService.isGuest;
  }

  /// Pick image with automatic JPEG conversion and <= 1 MB compression pipeline.
  /// Checks guest mode and blocks uploads if [context] is provided unless
  /// [bypassGuestRestriction] is true (e.g. registration & ID proof flows).
  static Future<XFile?> pickImage({
    BuildContext? context,
    ImageSource source = ImageSource.camera,
    double maxWidth = 1920,
    double maxHeight = 1920,
    int imageQuality = 85,
    bool bypassGuestRestriction = false,
    bool skipCompression = false,
  }) async {
    if (shouldBlockGuestUpload(
      hasContext: context != null,
      bypassGuestRestriction: bypassGuestRestriction,
    )) {
      GuestPermissionService.showUploadRestrictedDialog(context!);
      return null;
    }

    final picked = await _picker.pickImage(
      source: source,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
    );

    if (picked == null) return null;
    if (kIsWeb || skipCompression) return picked;

    final compressedFile = await ImageCompressionService.compressImageFile(
      File(picked.path),
    );

    return XFile(
      compressedFile.path,
      name: '${DateTime.now().millisecondsSinceEpoch}.jpg',
      mimeType: 'image/jpeg',
    );
  }

  /// Pick image directly from Camera (JPEG <= 1 MB pipeline)
  static Future<XFile?> pickFromCamera({
    BuildContext? context,
    double maxWidth = 1920,
    double maxHeight = 1920,
    int imageQuality = 85,
    bool bypassGuestRestriction = false,
    bool skipCompression = false,
  }) async {
    return await pickImage(
      context: context,
      source: ImageSource.camera,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
      bypassGuestRestriction: bypassGuestRestriction,
      skipCompression: skipCompression,
    );
  }

  /// Pick image directly from Gallery (JPEG <= 1 MB pipeline)
  static Future<XFile?> pickFromGallery({
    BuildContext? context,
    double maxWidth = 1920,
    double maxHeight = 1920,
    int imageQuality = 85,
    bool bypassGuestRestriction = false,
    bool skipCompression = false,
  }) async {
    return await pickImage(
      context: context,
      source: ImageSource.gallery,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
      bypassGuestRestriction: bypassGuestRestriction,
      skipCompression: skipCompression,
    );
  }
}

