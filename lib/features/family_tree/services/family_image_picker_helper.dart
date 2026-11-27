import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;

/// Helper for picking, decoding, baking orientation and compressing profile photos
class FamilyImagePickerHelper {
  static Future<Uint8List?> pickAndCompressImage([
    ImageSource source = ImageSource.gallery,
  ]) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return null;

      final rawBytes = await picked.readAsBytes();
      final decoded = img.decodeImage(rawBytes);
      if (decoded == null) return null;

      final oriented = img.bakeOrientation(decoded);
      final jpgBytes = img.encodeJpg(oriented, quality: 80);
      return Uint8List.fromList(jpgBytes);
    } catch (e) {
      debugPrint('Error picking and compressing image: $e');
      return null;
    }
  }
}

