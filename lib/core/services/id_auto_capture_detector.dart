import 'dart:math' as math;
import 'dart:typed_data';
import 'id_image_quality_analyzer.dart';

/// Result of analyzing one live camera preview frame for automatic card capture.
class IdPreviewFrameEvaluation {
  final double meanLuma;
  final double contrastStdDev;
  final double sharpnessScore;
  final double motionDelta;
  final bool isLowLight;
  final bool hasCardSignal;
  final bool isSteady;
  final Uint8List roiSignature;

  const IdPreviewFrameEvaluation({
    required this.meanLuma,
    required this.contrastStdDev,
    required this.sharpnessScore,
    required this.motionDelta,
    required this.isLowLight,
    required this.hasCardSignal,
    required this.isSteady,
    required this.roiSignature,
  });

  bool get readyForAutoCapture => hasCardSignal && isSteady;
}

/// Evaluates live camera preview frames (center ID frame ROI) to detect when
/// a sharp, steady card is shown so capture fires automatically without a tap.
class IdAutoCaptureDetector {
  static const int _gridW = 40;
  static const int _gridH = 26;
  static const double _kMinContrast = 14.0;
  static const double _kMinSharpness = 36.0;
  static const double _kMaxMotionDelta = 14.0;

  /// Evaluates a Y/luma camera plane inside the center `1.586:1` card guide ROI.
  static IdPreviewFrameEvaluation evaluatePreviewPlane({
    required Uint8List planeBytes,
    required int width,
    required int height,
    required int bytesPerRow,
    int bytesPerPixel = 1,
    Uint8List? previousSignature,
  }) {
    final totalGrid = _gridW * _gridH;
    final signature = Uint8List(totalGrid);
    if (planeBytes.isEmpty || width < _gridW || height < _gridH || bytesPerRow <= 0) {
      return IdPreviewFrameEvaluation(
        meanLuma: 128,
        contrastStdDev: 0,
        sharpnessScore: 0,
        motionDelta: 255,
        isLowLight: false,
        hasCardSignal: false,
        isSteady: false,
        roiSignature: signature,
      );
    }

    final startX = (width * 0.12).round();
    final endX = (width * 0.88).round();
    final startY = (height * 0.22).round();
    final endY = (height * 0.78).round();
    final spanX = math.max(1, endX - startX);
    final spanY = math.max(1, endY - startY);

    double sum = 0;
    for (int gy = 0; gy < _gridH; gy++) {
      final py = (startY + (gy * spanY) ~/ _gridH).clamp(0, height - 1);
      final rowOffset = py * bytesPerRow;
      for (int gx = 0; gx < _gridW; gx++) {
        final px = (startX + (gx * spanX) ~/ _gridW).clamp(0, width - 1);
        final idx = (rowOffset + px * bytesPerPixel).clamp(0, planeBytes.length - 1);
        final val = planeBytes[idx];
        signature[gy * _gridW + gx] = val;
        sum += val;
      }
    }

    final mean = sum / totalGrid;
    double varSum = 0;
    for (int i = 0; i < totalGrid; i++) {
      final d = signature[i] - mean;
      varSum += d * d;
    }
    final stdDev = math.sqrt(varSum / totalGrid);

    double lapSum = 0;
    double lapSqSum = 0;
    int lapCount = 0;
    for (int gy = 1; gy < _gridH - 1; gy++) {
      final row = gy * _gridW;
      for (int gx = 1; gx < _gridW - 1; gx++) {
        final idx = row + gx;
        final lap = (4 * signature[idx]) -
            signature[idx - 1] -
            signature[idx + 1] -
            signature[idx - _gridW] -
            signature[idx + _gridW];
        lapSum += lap;
        lapSqSum += lap * lap;
        lapCount++;
      }
    }
    final lapMean = lapCount == 0 ? 0.0 : lapSum / lapCount;
    final sharpness = lapCount == 0
        ? 0.0
        : math.max(0.0, (lapSqSum / lapCount) - (lapMean * lapMean));

    double motion = 255.0;
    if (previousSignature != null && previousSignature.length == totalGrid) {
      int diffSum = 0;
      for (int i = 0; i < totalGrid; i++) {
        diffSum += (signature[i] - previousSignature[i]).abs();
      }
      motion = diffSum / totalGrid;
    }

    final bool lowLight = IdImageQualityAnalyzer.isLowLight(mean);
    final bool hasCard =
        mean >= 32.0 &&
        mean <= 245.0 &&
        stdDev >= _kMinContrast &&
        sharpness >= _kMinSharpness;
    final bool steady = motion < _kMaxMotionDelta;

    return IdPreviewFrameEvaluation(
      meanLuma: mean,
      contrastStdDev: stdDev,
      sharpnessScore: sharpness,
      motionDelta: motion,
      isLowLight: lowLight,
      hasCardSignal: hasCard,
      isSteady: steady,
      roiSignature: signature,
    );
  }
}
