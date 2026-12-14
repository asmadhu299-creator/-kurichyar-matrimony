import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// User-confirmed crop bounds from the `"ഫോട്ടോ ക്രോപ്പ് ചെയ്യുക"` modal.
class Step8CropSelection {
  final Uint8List sourceBytes;
  final double cropLeft;
  final double cropTop;
  final double cropWidth;
  final double cropHeight;

  const Step8CropSelection({
    required this.sourceBytes,
    required this.cropLeft,
    required this.cropTop,
    required this.cropWidth,
    required this.cropHeight,
  });
}

/// Encoded passport-proportioned Step 8 profile photo metadata & JPEG bytes.
class Step8PassportEncodeResult {
  final Uint8List bytes;
  final int width;
  final int height;

  const Step8PassportEncodeResult({
    required this.bytes,
    required this.width,
    required this.height,
  });

  double get sizeKb => bytes.length / 1024.0;
}

/// Interactive passport-face cropping and <= 200 KB (~100-120 KB target) JPEG
/// compression helper scoped strictly to Registration Step 8 (`P-108`).
class Step8PassportPhotoHelper {
  static const double passportAspectRatio = 3.5 / 4.5;
  static const int maxPassportBytes = 200 * 1024; // Strict 200 KB ceiling
  static const int targetIdealMaxBytes = 122 * 1024; // ~100-120 KB target
  static const int targetIdealMinBytes = 75 * 1024;

  /// Reads source bytes for re-cropping from raw memory, local path, or HTTP URL.
  static Future<Uint8List?> resolveEditableBytes({
    Uint8List? rawBytes,
    Uint8List? currentBytes,
    String? localPath,
    String? remoteUrl,
  }) async {
    if (rawBytes != null && rawBytes.isNotEmpty) return rawBytes;
    if (currentBytes != null && currentBytes.isNotEmpty) return currentBytes;
    if (!kIsWeb && localPath != null && localPath.isNotEmpty) {
      try {
        final f = File(localPath);
        if (f.existsSync()) return await f.readAsBytes();
      } catch (_) {}
    }
    if (remoteUrl != null && remoteUrl.trim().startsWith('http')) {
      try {
        final resp = await http
            .get(Uri.parse(remoteUrl.trim()))
            .timeout(const Duration(seconds: 15));
        if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
          return resp.bodyBytes;
        }
      } catch (_) {}
    }
    return null;
  }

  /// Decodes oriented pixel width & height off the UI thread when preparing cropper UI.
  static Future<({int width, int height})?> readOrientedDimensions(
    Uint8List bytes,
  ) {
    return compute(_readDimsSync, bytes);
  }

  static ({int width, int height})? _readDimsSync(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final oriented = img.bakeOrientation(decoded);
    return (width: oriented.width, height: oriented.height);
  }

  /// Maps InteractiveViewer matrix (`scale`, `tx`, `ty`) and crop viewport size
  /// to normalized `[0..1]` fractional bounds inside the source image.
  static ({double left, double top, double width, double height})
  computeNormalizedCropRect({
    required int imageWidth,
    required int imageHeight,
    required double viewportWidth,
    required double viewportHeight,
    required double scale,
    required double translateX,
    required double translateY,
  }) {
    if (imageWidth <= 0 ||
        imageHeight <= 0 ||
        viewportWidth <= 0 ||
        viewportHeight <= 0) {
      return (left: 0.0, top: 0.0, width: 1.0, height: 1.0);
    }

    final double safeScale = scale <= 0 ? 1.0 : scale;
    final double coverScale = math.max(
      viewportWidth / imageWidth,
      viewportHeight / imageHeight,
    );

    final double rawLeft = (-translateX / safeScale) / coverScale;
    final double rawTop = (-translateY / safeScale) / coverScale;
    final double rawRight =
        ((viewportWidth - translateX) / safeScale) / coverScale;
    final double rawBottom =
        ((viewportHeight - translateY) / safeScale) / coverScale;

    final double leftPx = rawLeft.clamp(0.0, imageWidth - 1.0);
    final double topPx = rawTop.clamp(0.0, imageHeight - 1.0);
    final double rightPx = rawRight.clamp(leftPx + 1.0, imageWidth.toDouble());
    final double bottomPx = rawBottom.clamp(topPx + 1.0, imageHeight.toDouble());

    return (
      left: leftPx / imageWidth,
      top: topPx / imageHeight,
      width: (rightPx - leftPx) / imageWidth,
      height: (bottomPx - topPx) / imageHeight,
    );
  }

  /// Crops & encodes a confirmed [Step8CropSelection] into <= 200 KB passport JPEG.
  static Future<Step8PassportEncodeResult> cropFromSelection(
    Step8CropSelection selection,
  ) {
    return cropAndEncodePassportBytes(
      selection.sourceBytes,
      cropLeft: selection.cropLeft,
      cropTop: selection.cropTop,
      cropWidth: selection.cropWidth,
      cropHeight: selection.cropHeight,
    );
  }

  /// Crops fractional face box and encodes a passport JPEG strictly <= 200 KB
  /// aiming around 100-120 KB average clarity without heavy pixelation.
  static Future<Step8PassportEncodeResult> cropAndEncodePassportBytes(
    Uint8List sourceBytes, {
    double cropLeft = 0.0,
    double cropTop = 0.0,
    double cropWidth = 1.0,
    double cropHeight = 1.0,
  }) {
    return compute(
      _cropAndEncodeSync,
      (
        bytes: sourceBytes,
        left: cropLeft,
        top: cropTop,
        width: cropWidth,
        height: cropHeight,
      ),
    );
  }

  static Step8PassportEncodeResult _cropAndEncodeSync(
    ({Uint8List bytes, double left, double top, double width, double height})
    args,
  ) {
    final decoded = img.decodeImage(args.bytes);
    if (decoded == null) {
      return Step8PassportEncodeResult(bytes: args.bytes, width: 0, height: 0);
    }
    final oriented = img.bakeOrientation(decoded);

    final int x = (args.left * oriented.width)
        .round()
        .clamp(0, math.max(0, oriented.width - 16));
    final int y = (args.top * oriented.height)
        .round()
        .clamp(0, math.max(0, oriented.height - 16));
    final int w = (args.width * oriented.width)
        .round()
        .clamp(16, oriented.width - x);
    final int h = (args.height * oriented.height)
        .round()
        .clamp(16, oriented.height - y);

    final cropped = img.copyCrop(oriented, x: x, y: y, width: w, height: h);

    // Resize to clean passport portrait frame (~700x900) keeping aspect intact.
    final int initialTargetH = math.min(900, math.max(540, cropped.height));
    final int initialTargetW = math.max(
      1,
      (initialTargetH * passportAspectRatio).round(),
    );

    const List<double> dimScales = [1.0, 0.85, 0.72, 0.6];
    const List<int> preferredQualities = [86, 80, 74, 68];

    Uint8List bestBytes = Uint8List(0);
    int bestW = initialTargetW;
    int bestH = initialTargetH;

    for (final dimScale in dimScales) {
      final int outW = math.max(315, (initialTargetW * dimScale).round());
      final int outH = math.max(405, (initialTargetH * dimScale).round());
      final resized = img.copyResize(
        cropped,
        width: outW,
        height: outH,
        interpolation: img.Interpolation.cubic,
      );

      final qStartBytes = Uint8List.fromList(
        img.encodeJpg(resized, quality: preferredQualities.first),
      );
      bestBytes = qStartBytes;
      bestW = resized.width;
      bestH = resized.height;

      if (qStartBytes.length <= targetIdealMinBytes) {
        final boostBytes = Uint8List.fromList(
          img.encodeJpg(resized, quality: 92),
        );
        if (boostBytes.length <= maxPassportBytes) {
          return Step8PassportEncodeResult(
            bytes: boostBytes,
            width: resized.width,
            height: resized.height,
          );
        }
        return Step8PassportEncodeResult(
          bytes: qStartBytes,
          width: resized.width,
          height: resized.height,
        );
      }

      for (final q in preferredQualities) {
        final candidate = Uint8List.fromList(img.encodeJpg(resized, quality: q));
        bestBytes = candidate;
        if (candidate.length <= targetIdealMaxBytes) {
          return Step8PassportEncodeResult(
            bytes: candidate,
            width: resized.width,
            height: resized.height,
          );
        }
      }

      if (bestBytes.length <= maxPassportBytes) {
        return Step8PassportEncodeResult(
          bytes: bestBytes,
          width: resized.width,
          height: resized.height,
        );
      }

      // Hard <= 200 KB safeguard on ultra-noisy textures.
      for (final lowQ in const [60, 52, 44, 36]) {
        final candidate = Uint8List.fromList(
          img.encodeJpg(resized, quality: lowQ),
        );
        bestBytes = candidate;
        if (candidate.length <= maxPassportBytes) {
          return Step8PassportEncodeResult(
            bytes: candidate,
            width: resized.width,
            height: resized.height,
          );
        }
      }
    }

    return Step8PassportEncodeResult(
      bytes: bestBytes,
      width: bestW,
      height: bestH,
    );
  }

  /// Writes cropped JPEG bytes to a temp file for ML Kit face quality checks.
  static Future<File?> writeTempPassportFile(Uint8List bytes) async {
    if (kIsWeb) return null;
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/step8_passport_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final f = File(path);
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }
}
