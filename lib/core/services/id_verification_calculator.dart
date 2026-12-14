import 'id_document_ocr_extractor.dart';
import 'id_image_quality_analyzer.dart';

/// Combined Step 7 verification calculation summary derived from photo quality,
/// OCR output, and user-entered/edited document number (never logs ID digits).
class IdVerificationSummary {
  final int overallScore;
  final int clarityScore;
  final bool numberMatchesPhoto;
  final bool formatValid;
  final bool cardTypeMatched;
  final String statusCode;
  final String labelMl;
  final String labelEn;

  const IdVerificationSummary({
    required this.overallScore,
    required this.clarityScore,
    required this.numberMatchesPhoto,
    required this.formatValid,
    required this.cardTypeMatched,
    required this.statusCode,
    required this.labelMl,
    required this.labelEn,
  });
}

/// Computes non-blocking ID verification metrics from photo + number inputs.
class IdVerificationCalculator {
  static IdVerificationSummary evaluate({
    required IdImageClarityResult? clarity,
    required String selectedIdType,
    required String? detectedIdType,
    required String? extractedNumber,
    required String enteredNumber,
    required String? rawOcrText,
    required int photoByteLength,
  }) {
    final int clarityPoints = clarity != null
        ? clarity.clarityScore.round().clamp(0, 100)
        : (photoByteLength > 1024 ? 70 : 0);

    final cleanEntered = enteredNumber.trim().toUpperCase();
    final cleanExtracted = (extractedNumber ?? '').trim().toUpperCase();
    final effectiveType =
        (detectedIdType != null && detectedIdType.trim().isNotEmpty)
            ? detectedIdType.trim()
            : selectedIdType;

    final bool hasNumber = cleanEntered.isNotEmpty;
    final bool formatValid =
        hasNumber &&
        IdDocumentOcrExtractor.matchesDocumentFormat(cleanEntered, effectiveType);

    final bool exactMatch =
        hasNumber && cleanExtracted.isNotEmpty && cleanEntered == cleanExtracted;
    final bool ocrTokenMatch =
        hasNumber &&
        rawOcrText != null &&
        rawOcrText.isNotEmpty &&
        IdDocumentOcrExtractor.containsRecognizedToken(rawOcrText, cleanEntered);
    final bool numberMatchesPhoto = exactMatch || ocrTokenMatch;

    final bool cardTypeMatched =
        detectedIdType != null && detectedIdType.trim().isNotEmpty;

    int score = (clarityPoints * 0.45).round();
    if (photoByteLength > 2048) score += 15;
    if (cardTypeMatched) score += 15;
    if (numberMatchesPhoto) {
      score += 20;
    } else if (hasNumber) {
      score += 8;
    }
    if (formatValid) score += 5;
    score = score.clamp(0, 100);

    if (numberMatchesPhoto && formatValid && (clarity?.isClear ?? true)) {
      return IdVerificationSummary(
        overallScore: score,
        clarityScore: clarityPoints,
        numberMatchesPhoto: true,
        formatValid: true,
        cardTypeMatched: cardTypeMatched,
        statusCode: 'matched_verified',
        labelMl: 'പരിശോധന സ്കോർ: $score% (ഫോട്ടോയും നമ്പറും ഒത്തുചേർന്നു ✓)',
        labelEn: 'Verification Score: $score% (Photo & ID number matched ✓)',
      );
    }

    if (hasNumber) {
      return IdVerificationSummary(
        overallScore: score,
        clarityScore: clarityPoints,
        numberMatchesPhoto: numberMatchesPhoto,
        formatValid: formatValid,
        cardTypeMatched: cardTypeMatched,
        statusCode: 'edited_or_entered',
        labelMl: 'പരിശോധന സ്കോർ: $score% (നൽകിയ നമ്പറും ഫോട്ടോയും രേഖപ്പെടുത്തി ✓)',
        labelEn: 'Verification Score: $score% (Photo & edited number recorded ✓)',
      );
    }

    return IdVerificationSummary(
      overallScore: score,
      clarityScore: clarityPoints,
      numberMatchesPhoto: false,
      formatValid: false,
      cardTypeMatched: cardTypeMatched,
      statusCode: 'photo_only',
      labelMl: 'പരിശോധന സ്കോർ: $score% (വ്യക്തമായ ഫോട്ടോ രേഖപ്പെടുത്തി ✓)',
      labelEn: 'Verification Score: $score% (Clear card photo recorded ✓)',
    );
  }
}
