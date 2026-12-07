import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/services/app_image_picker.dart';
import '../../../core/services/image_compression_service.dart';

/// Helper for picking, decoding, baking orientation and compressing profile photos
class FamilyImagePickerHelper {
  static Future<Uint8List?> pickAndCompressImage([
    ImageSource source = ImageSource.gallery,
  ]) async {
    try {
      final picked = await AppImagePicker.pickImage(
        source: source,
      );
      if (picked == null) return null;

      final rawBytes = await picked.readAsBytes();
      return await ImageCompressionService.compressImageBytes(rawBytes);
    } catch (e) {
      debugPrint('Error picking and compressing image: $e');
      return null;
    }
  }
}

