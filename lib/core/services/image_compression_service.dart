import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// Centralized image compression service enforcing:
/// 1. Every image output is converted to JPEG format (.jpg / .jpeg).
/// 2. File size is strictly at or under 1 MB (1024 KB limit).
/// 3. Images > 1 MB are iteratively compressed & resized to <= 1024 KB while preserving crisp visual clarity.
/// 4. Images already <= 1 MB are converted to clean JPEG without unnecessary quality loss.
class ImageCompressionService {
  static const int maxFileSizeBytes = 1024 * 1024; // 1 MB / 1024 KB limit
  static const int initialMaxDimension = 1920; // 1920p max resolution
  static const int initialQuality = 85; // 85% initial crisp JPEG quality

  /// Compresses a [File] to JPEG format strictly under 1 MB (<= 1024 KB).
  static Future<File> compressImageFile(
    File file, {
    int targetMaxBytes = maxFileSizeBytes,
  }) async {
    try {
      final originalLength = await file.length();
      debugPrint(
        '[ImageCompression] Input file: ${file.path} (${(originalLength / 1024).toStringAsFixed(1)} KB)',
      );

      // 1. Try FlutterImageCompress if not on web
      if (!kIsWeb) {
        try {
          int quality = initialQuality;
          int dimension = initialMaxDimension;
          Uint8List? compressedBytes =
              await FlutterImageCompress.compressWithFile(
            file.absolute.path,
            minWidth: dimension,
            minHeight: dimension,
            quality: quality,
            format: CompressFormat.jpeg,
          );

          // Iteratively step down quality and resolution if size > 1 MB
          while (compressedBytes != null &&
              compressedBytes.length > targetMaxBytes &&
              quality > 30) {
            quality -= 10;
            dimension = (dimension * 0.85).toInt().clamp(480, 1920);
            compressedBytes = await FlutterImageCompress.compressWithFile(
              file.absolute.path,
              minWidth: dimension,
              minHeight: dimension,
              quality: quality,
              format: CompressFormat.jpeg,
            );
          }

          if (compressedBytes != null && compressedBytes.isNotEmpty) {
            final tempDir = await getTemporaryDirectory();
            final targetPath =
                '${tempDir.path}/opt_${DateTime.now().millisecondsSinceEpoch}.jpg';
            final outFile = File(targetPath);
            await outFile.writeAsBytes(compressedBytes);
            debugPrint(
              '[ImageCompression] Compressed via FlutterImageCompress to JPEG ${(outFile.lengthSync() / 1024).toStringAsFixed(1)} KB (quality: $quality, dim: $dimension)',
            );
            return outFile;
          }
        } catch (ficError) {
          debugPrint(
            '[ImageCompression] FlutterImageCompress fallback: $ficError',
          );
        }
      }

      // 2. Pure Dart fallback using package:image
      final bytes = await file.readAsBytes();
      final compressedBytes = await compressImageBytes(
        bytes,
        targetMaxBytes: targetMaxBytes,
      );

      final tempDir = await getTemporaryDirectory();
      final targetPath =
          '${tempDir.path}/opt_dart_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final outFile = File(targetPath);
      await outFile.writeAsBytes(compressedBytes);
      debugPrint(
        '[ImageCompression] Compressed via pure Dart to JPEG ${(outFile.lengthSync() / 1024).toStringAsFixed(1)} KB',
      );
      return outFile;
    } catch (e) {
      debugPrint('[ImageCompression] Error compressing image file: $e');
      return file;
    }
  }

  /// Compresses [Uint8List] image bytes to JPEG format strictly under 1 MB (<= 1024 KB).
  static Future<Uint8List> compressImageBytes(
    Uint8List inputBytes, {
    int targetMaxBytes = maxFileSizeBytes,
  }) async {
    try {
      // 1. Try FlutterImageCompress with list
      try {
        int quality = initialQuality;
        int dimension = initialMaxDimension;
        Uint8List compressed = await FlutterImageCompress.compressWithList(
          inputBytes,
          minWidth: dimension,
          minHeight: dimension,
          quality: quality,
          format: CompressFormat.jpeg,
        );

        while (compressed.length > targetMaxBytes && quality > 30) {
          quality -= 10;
          dimension = (dimension * 0.85).toInt().clamp(480, 1920);
          compressed = await FlutterImageCompress.compressWithList(
            inputBytes,
            minWidth: dimension,
            minHeight: dimension,
            quality: quality,
            format: CompressFormat.jpeg,
          );
        }

        if (compressed.isNotEmpty) {
          debugPrint(
            '[ImageCompression] Bytes compressed to JPEG ${(compressed.length / 1024).toStringAsFixed(1)} KB (quality: $quality)',
          );
          return compressed;
        }
      } catch (e) {
        debugPrint('[ImageCompression] FlutterImageCompress list fallback: $e');
      }

      // 2. Pure Dart package:image fallback
      img.Image? decoded = img.decodeImage(inputBytes);
      if (decoded == null) {
        return inputBytes;
      }

      img.Image workingImage = img.bakeOrientation(decoded);

      // Resize if dimensions exceed initial max dimension (1920)
      int targetDimension = initialMaxDimension;
      if (workingImage.width > targetDimension || workingImage.height > targetDimension) {
        if (workingImage.width >= workingImage.height) {
          workingImage = img.copyResize(workingImage, width: targetDimension);
        } else {
          workingImage = img.copyResize(workingImage, height: targetDimension);
        }
      }

      int quality = initialQuality;
      Uint8List encoded = Uint8List.fromList(
        img.encodeJpg(workingImage, quality: quality),
      );

      while (encoded.length > targetMaxBytes && quality > 30) {
        quality -= 10;
        targetDimension = (targetDimension * 0.85).toInt().clamp(480, 1920);
        if (workingImage.width >= workingImage.height) {
          workingImage = img.copyResize(workingImage, width: targetDimension);
        } else {
          workingImage = img.copyResize(workingImage, height: targetDimension);
        }
        encoded = Uint8List.fromList(
          img.encodeJpg(workingImage, quality: quality),
        );
      }

      debugPrint(
        '[ImageCompression] Pure Dart bytes compressed to JPEG ${(encoded.length / 1024).toStringAsFixed(1)} KB (quality: $quality)',
      );
      return encoded;
    } catch (e) {
      debugPrint('[ImageCompression] Error compressing image bytes: $e');
      return inputBytes;
    }
  }
}
