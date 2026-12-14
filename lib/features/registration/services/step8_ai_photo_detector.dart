import 'package:flutter/foundation.dart';
import 'step8_photo_marker_rules.dart';
import 'step8_photo_metadata_reader.dart';

/// Result of Step 8 (`P-108`) metadata-based AI & screenshot photo inspection.
class Step8AiPhotoDetectionResult {
  final bool isAiGenerated;
  final bool isScreenshot;
  final String reasonCode;
  final String? matchedSignal;
  final String errorMessageMl;

  const Step8AiPhotoDetectionResult({
    required this.isAiGenerated,
    this.isScreenshot = false,
    required this.reasonCode,
    this.matchedSignal,
    this.errorMessageMl = '',
  });

  bool get isBlocked => isAiGenerated || isScreenshot;
  bool get isAllowed => !isBlocked;
}

/// Inspects Registration Step 8 (`P-108`) primary profile photos solely via
/// metadata markers (EXIF software/comment/description tags, XMP, C2PA, PNG
/// text chunks, JPEG APP/COM markers, WebP/HEIC metadata) and filename/path/MIME
/// indicators — without camera make/model gating or OCR text scanning.
class Step8AiPhotoDetector {
  static const String kAiGeneratedRejectedMl =
      'AI നിർമ്മിത (AI-generated) ഫോട്ടോകൾ അനുവദനീയമല്ല. ദയവായി നിങ്ങളുടെ യഥാർത്ഥ മുഖം വ്യക്തമായി കാണുന്ന ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുക.';

  static const String kScreenshotRejectedMl =
      'സ്ക്രീൻഷോട്ട് (Screenshot) ഫോട്ടോകൾ അനുവദനീയമല്ല. ദയവായി നിങ്ങളുടെ യഥാർത്ഥ ക്യാമറ/ഗാലറി ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുക.';

  /// Runs fast filename/path/MIME and isolate-offloaded container/EXIF inspection.
  static Future<Step8AiPhotoDetectionResult> inspect({
    required Uint8List bytes,
    String? fileName,
    String? filePath,
    String? mimeType,
  }) async {
    final pathCheck = inspectPathAndMime(
      fileName: fileName,
      filePath: filePath,
      mimeType: mimeType,
    );
    if (pathCheck.isBlocked) {
      return pathCheck;
    }

    if (bytes.isEmpty) {
      return const Step8AiPhotoDetectionResult(
        isAiGenerated: false,
        reasonCode: 'empty_bytes',
      );
    }

    return compute(_inspectMetadataSync, bytes);
  }

  /// Checks filename, full path, and MIME type markers for AI/screenshot hints.
  static Step8AiPhotoDetectionResult inspectPathAndMime({
    String? fileName,
    String? filePath,
    String? mimeType,
  }) {
    final match = Step8PhotoMarkerRules.matchPathAndMime(
      fileName: fileName,
      filePath: filePath,
      mimeType: mimeType,
    );
    if (match == null) {
      return const Step8AiPhotoDetectionResult(
        isAiGenerated: false,
        reasonCode: 'clean_path',
      );
    }
    return _toResult(match);
  }

  /// Inspects raw container headers/chunks (PNG/JPEG/WebP/HEIC) & non-camera EXIF.
  static Step8AiPhotoDetectionResult inspectContainerMetadata(Uint8List bytes) {
    return _inspectMetadataSync(bytes);
  }

  static Step8AiPhotoDetectionResult _inspectMetadataSync(Uint8List bytes) {
    if (Step8PhotoMetadataReader.isSvgOrGifHeader(bytes)) {
      return const Step8AiPhotoDetectionResult(
        isAiGenerated: true,
        reasonCode: 'synthetic_format',
        matchedSignal: 'svg_or_gif',
        errorMessageMl: kAiGeneratedRejectedMl,
      );
    }

    final meta = Step8PhotoMetadataReader.extractAll(bytes);

    final containerMatch = Step8PhotoMarkerRules.matchMetadataText(
      meta.containerText,
      aiReasonCode: 'ai_container_metadata',
      screenshotReasonCode: 'screenshot_container_metadata',
    );
    if (containerMatch != null) {
      return _toResult(containerMatch);
    }

    final exifMatch = Step8PhotoMarkerRules.matchMetadataText(
      meta.exifText,
      aiReasonCode: 'ai_exif_metadata',
      screenshotReasonCode: 'screenshot_exif_metadata',
    );
    if (exifMatch != null) {
      return _toResult(exifMatch);
    }

    return const Step8AiPhotoDetectionResult(
      isAiGenerated: false,
      isScreenshot: false,
      reasonCode: 'valid_photo',
    );
  }

  static Step8AiPhotoDetectionResult _toResult(Step8MetadataMatch match) {
    switch (match.kind) {
      case Step8MetadataBlockKind.screenshot:
        return Step8AiPhotoDetectionResult(
          isAiGenerated: false,
          isScreenshot: true,
          reasonCode: match.reasonCode,
          matchedSignal: match.signal,
          errorMessageMl: kScreenshotRejectedMl,
        );
      case Step8MetadataBlockKind.aiGenerated:
      case Step8MetadataBlockKind.syntheticFormat:
        return Step8AiPhotoDetectionResult(
          isAiGenerated: true,
          isScreenshot: false,
          reasonCode: match.reasonCode,
          matchedSignal: match.signal,
          errorMessageMl: kAiGeneratedRejectedMl,
        );
    }
  }
}
