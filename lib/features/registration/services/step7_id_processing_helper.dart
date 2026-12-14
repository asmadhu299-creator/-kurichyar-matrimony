import 'package:flutter/material.dart';
import '../../../core/services/id_document_ocr_extractor.dart';

/// Pure coordination & Malayalam blurry-photo prompt helpers for Step 7 ID capture.
class Step7IdProcessingHelper {
  /// Clears stale numbers belonging to an earlier card and decides whether a
  /// newly captured document's OCR number should populate the text controller.
  static ({
    String nextNumber,
    bool shouldUpdateText,
    bool resetManualEditFlag,
    String? nextAutoFilledNumber,
  }) resolveNumberForNewDocument({
    required String existingText,
    required bool hasManuallyEdited,
    required String? lastAutoFilledNumber,
    required String? detectedType,
    required String? extractedNumber,
  }) {
    final existing = existingText.trim();
    final extracted = extractedNumber?.trim() ?? '';

    final bool matchesAutoFill =
        lastAutoFilledNumber != null && existing == lastAutoFilledNumber;
    final bool mismatchesNewCard =
        existing.isNotEmpty &&
        detectedType != null &&
        detectedType.isNotEmpty &&
        !IdDocumentOcrExtractor.matchesDocumentFormat(existing, detectedType);

    final bool shouldClearStale =
        existing.isNotEmpty &&
        (!hasManuallyEdited || matchesAutoFill || mismatchesNewCard);

    if (extracted.isNotEmpty && (shouldClearStale || existing.isEmpty)) {
      return (
        nextNumber: extracted,
        shouldUpdateText: true,
        resetManualEditFlag: true,
        nextAutoFilledNumber: extracted,
      );
    }

    if (shouldClearStale) {
      return (
        nextNumber: '',
        shouldUpdateText: true,
        resetManualEditFlag: true,
        nextAutoFilledNumber: null,
      );
    }

    return (
      nextNumber: existing,
      shouldUpdateText: false,
      resetManualEditFlag: false,
      nextAutoFilledNumber: extracted.isNotEmpty ? extracted : lastAutoFilledNumber,
    );
  }

  /// Prompts the user in Malayalam when a captured/picked ID photo is blurry,
  /// too dark, or washed out with glare before accepting it.
  static Future<void> showClarityWarningDialog(
    BuildContext context, {
    required String messageMl,
    required VoidCallback onRetryCamera,
    required VoidCallback onPickGallery,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.blur_on_rounded, color: Color(0xFFB45309)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'വ്യക്തമായ ഫോട്ടോ ആവശ്യമാണ്',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Text(
          messageMl,
          style: const TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              onPickGallery();
            },
            child: const Text('ഗാലറി'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              onRetryCamera();
            },
            icon: const Icon(Icons.camera_alt_rounded, size: 18),
            label: const Text('വീണ്ടും എടുക്കുക'),
          ),
        ],
      ),
    );
  }
}
