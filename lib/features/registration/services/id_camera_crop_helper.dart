import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Auto-aligns and crops captured ID card photos cleanly around card edges/corners
/// using foreground/edge boundary detection with a safe 1.586:1 frame fallback.
class IdCameraCropHelper {
  static Future<String> cropToCardFrame(
    String sourcePath, {
    bool allowCenterFallback = true,
  }) async {
    try {
      final rawBytes = await File(sourcePath).readAsBytes();
      final croppedBytes = await cropBytesToCardFrame(
        rawBytes,
        allowCenterFallback: allowCenterFallback,
      );
      if (croppedBytes == null || croppedBytes.isEmpty) return sourcePath;
      final outPath = '${sourcePath}_framed.jpg';
      await File(outPath).writeAsBytes(croppedBytes, flush: true);
      return outPath;
    } catch (_) {
      return sourcePath;
    }
  }

  /// Crops raw image bytes cleanly to the detected card rectangle (off UI thread).
  static Future<Uint8List?> cropBytesToCardFrame(
    Uint8List rawBytes, {
    bool allowCenterFallback = true,
  }) {
    return compute(
      _cropSync,
      (bytes: rawBytes, allowCenterFallback: allowCenterFallback),
    );
  }

  static Uint8List? _cropSync(
    ({Uint8List bytes, bool allowCenterFallback}) args,
  ) {
    final decoded = img.decodeImage(args.bytes);
    if (decoded == null) return null;
    final oriented = img.bakeOrientation(decoded);
    if (oriented.width < 100 || oriented.height < 60) return null;

    final edgeBox = _detectCardEdgeRect(oriented);
    if (edgeBox == null && !args.allowCenterFallback) {
      return null;
    }
    final rect = edgeBox ?? _defaultCenterCardRect(oriented);

    final cropped = img.copyCrop(
      oriented,
      x: rect.x,
      y: rect.y,
      width: rect.width,
      height: rect.height,
    );
    return Uint8List.fromList(img.encodeJpg(cropped, quality: 90));
  }

  static ({int x, int y, int width, int height})? _detectCardEdgeRect(
    img.Image oriented,
  ) {
    final proxy = oriented.width > 240
        ? img.copyResize(oriented, width: 240)
        : oriented;
    final pw = proxy.width;
    final ph = proxy.height;
    if (pw < 40 || ph < 30) return null;

    // Sample perimeter background luma median-ish average.
    double borderSum = 0;
    int borderCount = 0;
    for (int x = 0; x < pw; x++) {
      for (final y in [0, 1, ph - 2, ph - 1]) {
        final p = proxy.getPixel(x, y);
        borderSum += 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
        borderCount++;
      }
    }
    final bgLuma = borderSum / math.max(1, borderCount);

    int minX = pw;
    int minY = ph;
    int maxX = 0;
    int maxY = 0;
    int fgCount = 0;

    for (int y = 2; y < ph - 2; y++) {
      for (int x = 2; x < pw - 2; x++) {
        final p = proxy.getPixel(x, y);
        final pr = proxy.getPixel(x + 1, y);
        final pb = proxy.getPixel(x, y + 1);
        final luma = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
        final grad = (luma - (0.299 * pr.r + 0.587 * pr.g + 0.114 * pr.b)).abs() +
            (luma - (0.299 * pb.r + 0.587 * pb.g + 0.114 * pb.b)).abs();
        if ((luma - bgLuma).abs() > 26.0 || grad > 28.0) {
          if (x < minX) minX = x;
          if (y < minY) minY = y;
          if (x > maxX) maxX = x;
          if (y > maxY) maxY = y;
          fgCount++;
        }
      }
    }

    if (fgCount < (pw * ph * 0.08)) return null;
    final boxW = maxX - minX + 1;
    final boxH = maxY - minY + 1;
    if (boxW < pw * 0.42 || boxH < ph * 0.28) return null;
    final aspect = boxW / math.max(1, boxH);
    if (aspect < 1.1 || aspect > 2.2) return null;

    // Map back to full-resolution pixels with a 3% outward margin so corners stay unclipped.
    final scaleX = oriented.width / pw;
    final scaleY = oriented.height / ph;
    final padX = (boxW * scaleX * 0.03).round();
    final padY = (boxH * scaleY * 0.03).round();

    final left = ((minX * scaleX).round() - padX).clamp(0, oriented.width - 2);
    final top = ((minY * scaleY).round() - padY).clamp(0, oriented.height - 2);
    final right = ((maxX * scaleX).round() + padX).clamp(left + 1, oriented.width);
    final bottom = ((maxY * scaleY).round() + padY).clamp(top + 1, oriented.height);

    return (x: left, y: top, width: right - left, height: bottom - top);
  }

  static ({int x, int y, int width, int height}) _defaultCenterCardRect(
    img.Image oriented,
  ) {
    const double cardRatio = 1.586;
    int cropW;
    int cropH;
    if (oriented.width >= oriented.height) {
      cropH = (oriented.height * 0.88).round();
      cropW = (cropH * cardRatio).round().clamp(1, oriented.width);
      cropH = math.min(cropH, (cropW / cardRatio).round());
    } else {
      cropW = (oriented.width * 0.92).round();
      cropH = (cropW / cardRatio).round().clamp(1, oriented.height);
    }
    final offsetX = ((oriented.width - cropW) / 2).round().clamp(0, oriented.width - cropW);
    final offsetY = ((oriented.height - cropH) / 2).round().clamp(0, oriented.height - cropH);
    return (x: offsetX, y: offsetY, width: cropW, height: cropH);
  }
}
