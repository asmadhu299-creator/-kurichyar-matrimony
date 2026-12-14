import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Result of Step 7 ID document clarity, exposure, and sharpness analysis.
class IdImageClarityResult {
  final bool isClear;
  final double sharpnessScore;
  final double meanBrightness;
  final double contrastStdDev;
  final double clarityScore;
  final String issueCode;
  final String messageMl;

  const IdImageClarityResult({
    required this.isClear,
    required this.sharpnessScore,
    required this.meanBrightness,
    required this.contrastStdDev,
    required this.clarityScore,
    required this.issueCode,
    required this.messageMl,
  });
}

/// Evaluates ID card photo clarity (blur/sharpness/lighting) and low-light
/// ambient camera brightness for dark-room auto flash.
class IdImageQualityAnalyzer {
  static const double kLowLightLumaThreshold = 72.0;
  static const double kMinSharpnessVariance = 24.0;
  static const double kMinContrastStdDev = 12.0;
  static const double kMinBrightness = 26.0;
  static const double kMaxBrightness = 245.0;

  /// Estimates average luma (`0..255`) from a camera Y/luma plane buffer.
  static double estimateLumaFromPlaneBytes(Uint8List planeBytes) {
    if (planeBytes.isEmpty) return 128.0;
    final step = math.max(1, planeBytes.length ~/ 2048);
    int sum = 0;
    int count = 0;
    for (int i = 0; i < planeBytes.length; i += step) {
      sum += planeBytes[i];
      count++;
    }
    return count == 0 ? 128.0 : sum / count;
  }

  /// Returns true when camera lighting is dim enough to enable auto flash/torch.
  static bool isLowLight(double meanLuma) => meanLuma < kLowLightLumaThreshold;

  /// Runs image clarity analysis off the main UI isolate via `compute`.
  static Future<IdImageClarityResult> analyzeBytes(Uint8List bytes) {
    return compute(_analyzeSync, bytes);
  }

  static IdImageClarityResult _analyzeSync(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null || decoded.width < 16 || decoded.height < 16) {
      return const IdImageClarityResult(
        isClear: false,
        sharpnessScore: 0,
        meanBrightness: 0,
        contrastStdDev: 0,
        clarityScore: 0,
        issueCode: 'unreadable',
        messageMl:
            'ഫോട്ടോ വായിക്കാൻ സാധിക്കുന്നില്ല. ദയവായി വ്യക്തമായ കാർഡ് ഫോട്ടോ വീണ്ടും എടുക്കുക.',
      );
    }

    final baked = img.bakeOrientation(decoded);
    final scaled = baked.width > 320
        ? img.copyResize(baked, width: 320)
        : baked;
    final w = scaled.width;
    final h = scaled.height;
    final total = w * h;
    final luma = Float64List(total);

    double lumaSum = 0;
    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final p = scaled.getPixel(x, y);
        final val = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
        luma[y * w + x] = val;
        lumaSum += val;
      }
    }

    final mean = lumaSum / total;
    double varSum = 0;
    for (int i = 0; i < total; i++) {
      final d = luma[i] - mean;
      varSum += d * d;
    }
    final stdDev = math.sqrt(varSum / total);

    double lapSum = 0;
    double lapSqSum = 0;
    int lapCount = 0;
    for (int y = 1; y < h - 1; y++) {
      final row = y * w;
      for (int x = 1; x < w - 1; x++) {
        final idx = row + x;
        final lap = (4 * luma[idx]) -
            luma[idx - 1] -
            luma[idx + 1] -
            luma[idx - w] -
            luma[idx + w];
        lapSum += lap;
        lapSqSum += lap * lap;
        lapCount++;
      }
    }

    final lapMean = lapCount == 0 ? 0.0 : lapSum / lapCount;
    final sharpness = lapCount == 0
        ? 0.0
        : math.max(0.0, (lapSqSum / lapCount) - (lapMean * lapMean));

    final clarityScore = ((sharpness / 140.0).clamp(0.0, 1.0) * 65.0) +
        ((stdDev / 48.0).clamp(0.0, 1.0) * 35.0);

    if (mean < kMinBrightness) {
      return IdImageClarityResult(
        isClear: false,
        sharpnessScore: sharpness,
        meanBrightness: mean,
        contrastStdDev: stdDev,
        clarityScore: clarityScore,
        issueCode: 'too_dark',
        messageMl:
            'ചിത്രം വളരെ ഇരുണ്ടതാണ്. ദയവായി നല്ല വെളിച്ചത്തിലോ ഫ്ലാഷ് ഓൺ ചെയ്തോ വ്യക്തമായ ഫോട്ടോ എടുക്കുക.',
      );
    }

    if (mean > kMaxBrightness && stdDev < 22.0) {
      return IdImageClarityResult(
        isClear: false,
        sharpnessScore: sharpness,
        meanBrightness: mean,
        contrastStdDev: stdDev,
        clarityScore: clarityScore,
        issueCode: 'overexposed',
        messageMl:
            'ഫ്ലാഷ് തിളക്കം കാരണം വിവരങ്ങൾ വ്യക്തമല്ല. ദയവായി തിളക്കമില്ലാതെ വ്യക്തമായ ഫോട്ടോ എടുക്കുക.',
      );
    }

    if (sharpness < kMinSharpnessVariance || stdDev < kMinContrastStdDev) {
      return IdImageClarityResult(
        isClear: false,
        sharpnessScore: sharpness,
        meanBrightness: mean,
        contrastStdDev: stdDev,
        clarityScore: clarityScore,
        issueCode: 'blurry',
        messageMl:
            'ഫോട്ടോ വ്യക്തമല്ല (മങ്ങിയ ചിത്രമാണ്). ദയവായി കാർഡിലെ അക്ഷരങ്ങൾ വായിക്കാൻ കഴിയുന്ന വ്യക്തമായ ഫോട്ടോ വീണ്ടും എടുക്കുക.',
      );
    }

    return IdImageClarityResult(
      isClear: true,
      sharpnessScore: sharpness,
      meanBrightness: mean,
      contrastStdDev: stdDev,
      clarityScore: clarityScore,
      issueCode: 'clear',
      messageMl: 'ചിത്രം വ്യക്തമാണ് ✓',
    );
  }
}
