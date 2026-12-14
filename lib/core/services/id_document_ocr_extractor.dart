/// Extracts ID numbers and detects card types from OCR text for Aadhaar, PAN,
/// Driving Licence, Voter ID, Passport, and Bank Passbook.
class IdDocumentOcrExtractor {
  /// Returns true when OCR output may populate the ID number field without
  /// overwriting an active manual edit by the user.
  static bool shouldAutoFillExtractedNumber({
    required bool hasManuallyEdited,
    required String currentText,
    required String? extractedNumber,
  }) {
    if (extractedNumber == null || extractedNumber.trim().isEmpty) {
      return false;
    }
    return !hasManuallyEdited || currentText.trim().isEmpty;
  }

  /// Detects which supported ID card is present in [rawText] using card headers
  /// first, falling back to unambiguous ID patterns when headers are cropped out.
  static String? detectCardType(String rawText, {String? preferredType}) {
    final upper = _normalizeInput(rawText);
    if (upper.isEmpty) return null;

    if (upper.contains('INCOME TAX') ||
        upper.contains('PERMANENT ACCOUNT') ||
        upper.contains('പാൻ')) {
      return 'PAN Card';
    }
    if (upper.contains('DRIVING LICEN') ||
        upper.contains('MOTOR VEHICLE') ||
        upper.contains('UNION OF INDIA') ||
        upper.contains('TRANSPORT DEPARTMENT') ||
        upper.contains('DL NO') ||
        upper.contains('ലൈസൻസ്')) {
      return 'Driving Licence';
    }
    if (upper.contains('ELECTION COMMISSION') ||
        upper.contains('ELECTOR') ||
        upper.contains('EPIC') ||
        upper.contains('വോട്ടർ')) {
      return 'Voter ID';
    }
    if (upper.contains('REPUBLIC OF INDIA') ||
        upper.contains('PASSPORT') ||
        upper.contains('P<IND') ||
        upper.contains('പാസ്പോർട്ട്')) {
      return 'Passport';
    }
    if (upper.contains('AADHAAR') ||
        upper.contains('UIDAI') ||
        upper.contains('MERA AADHAAR') ||
        upper.contains('UNIQUE IDENTIFICATION') ||
        upper.contains('ആധാർ')) {
      return 'Aadhaar Card';
    }

    // Without headers, check preferred type first, then unique format patterns.
    final candidates = <String>[
      if (preferredType != null && preferredType.trim().isNotEmpty)
        preferredType.trim(),
      'PAN Card',
      'Driving Licence',
      'Voter ID',
      'Passport',
      'Aadhaar Card',
    ];
    final seen = <String>{};
    for (final candidate in candidates) {
      if (!seen.add(candidate)) continue;
      if (extractIdNumber(upper, candidate) != null) {
        return candidate;
      }
    }
    return null;
  }

  /// Inspects [rawText] to detect the actual card type and extract its ID number.
  /// Never rejects uploads when card type differs from [preferredType].
  static ({String? detectedType, String? number}) inspectDocument(
    String rawText, {
    String? preferredType,
  }) {
    final upper = _normalizeInput(rawText);
    if (upper.isEmpty) return (detectedType: null, number: null);

    final detectedType = detectCardType(upper, preferredType: preferredType);
    if (detectedType != null) {
      return (
        detectedType: detectedType,
        number: extractIdNumber(upper, detectedType),
      );
    }
    if (preferredType != null && preferredType.trim().isNotEmpty) {
      return (
        detectedType: null,
        number: extractIdNumber(upper, preferredType),
      );
    }
    return (detectedType: null, number: null);
  }

  /// Extracts an ID number for [idType], falling back to another detected card
  /// when card keywords/patterns identify a different supported document.
  static ({String? number, String? detectedType}) extractWithFallbackType(
    String rawText,
    String idType,
  ) {
    final inspected = inspectDocument(rawText, preferredType: idType);
    final changedType = inspected.detectedType != null &&
            inspected.detectedType != idType
        ? inspected.detectedType
        : null;
    return (number: inspected.number, detectedType: changedType);
  }

  /// Extracts a normalized ID number matching [idType] from OCR [rawText].
  static String? extractIdNumber(String rawText, String idType) {
    final upperText = _normalizeInput(rawText);
    if (upperText.isEmpty) return null;
    final cleanType = idType.trim().toLowerCase();

    if (cleanType.contains('aadhaar') || cleanType.contains('ആധാർ')) {
      return _extractAadhaar(upperText);
    }
    if (cleanType.contains('pan') || cleanType.contains('പാൻ')) {
      return _extractPan(upperText);
    }
    if (cleanType.contains('driving') ||
        cleanType.contains('licence') ||
        cleanType.contains('license') ||
        cleanType.contains('ലൈസൻസ്')) {
      return _extractDrivingLicence(upperText);
    }
    if (cleanType.contains('voter') ||
        cleanType.contains('epic') ||
        cleanType.contains('വോട്ടർ')) {
      return _extractVoterId(upperText);
    }
    if (cleanType.contains('passport') || cleanType.contains('പാസ്പോർട്ട്')) {
      return _extractPassport(upperText);
    }
    if (cleanType.contains('passbook') ||
        cleanType.contains('bank') ||
        cleanType.contains('പാസ്ബുക്ക്')) {
      final matchAcc = RegExp(r'\b\d{9,18}\b').firstMatch(upperText);
      return matchAcc?.group(0);
    }
    return null;
  }

  /// Checks whether [number] structurally fits [idType] so stale previous-card
  /// numbers (e.g. an old Aadhaar when uploading a PAN) can be cleared cleanly.
  static bool matchesDocumentFormat(String number, String idType) {
    final compact = _normalizeInput(number).replaceAll(RegExp(r'[\s/\-.]'), '');
    if (compact.isEmpty) return false;
    final cleanType = idType.trim().toLowerCase();

    if (cleanType.contains('aadhaar') || cleanType.contains('ആധാർ')) {
      return RegExp(r'^\d{12}$').hasMatch(compact);
    }
    if (cleanType.contains('pan') || cleanType.contains('പാൻ')) {
      return RegExp(r'^[A-Z]{5}\d{4}[A-Z]$').hasMatch(compact);
    }
    if (cleanType.contains('driving') ||
        cleanType.contains('licence') ||
        cleanType.contains('license') ||
        cleanType.contains('ലൈസൻസ്')) {
      return RegExp(r'^[A-Z]{2}\d{2}[A-Z]?\d{9,12}$').hasMatch(compact);
    }
    if (cleanType.contains('voter') ||
        cleanType.contains('epic') ||
        cleanType.contains('വോട്ടർ')) {
      return RegExp(r'^[A-Z]{3}\d{7}$').hasMatch(compact) ||
          RegExp(r'^[A-Z]{2}\d{11,12}$').hasMatch(compact);
    }
    if (cleanType.contains('passport') || cleanType.contains('പാസ്പോർട്ട്')) {
      return RegExp(r'^[A-Z]{1,2}\d{6,7}$').hasMatch(compact);
    }
    return false;
  }

  /// Returns true when the normalized digits/letters of [idNumber] appear in
  /// [rawText] (or vice-versa for minor OCR confusions), without logging IDs.
  static bool containsRecognizedToken(String rawText, String idNumber) {
    final cleanNum = _normalizeInput(idNumber).replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (cleanNum.length < 4) return false;
    final cleanText =
        _normalizeInput(rawText).replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (cleanText.contains(cleanNum)) return true;
    final fixedText = _fixDigitConfusions(cleanText);
    final fixedNum = _fixDigitConfusions(cleanNum);
    return fixedText.contains(fixedNum);
  }

  static String _normalizeInput(String rawText) {
    return rawText
        .toUpperCase()
        .replaceAll(RegExp(r'[\u2013\u2014]'), '-')
        .replaceAll('\u00A0', ' ')
        .trim();
  }

  static String _fixDigitConfusions(String s) {
    return s
        .replaceAll('O', '0')
        .replaceAll('D', '0')
        .replaceAll('I', '1')
        .replaceAll('L', '1')
        .replaceAll('S', '5')
        .replaceAll('B', '8')
        .replaceAll('Z', '2');
  }

  static int _digitCount(String s) => RegExp(r'\d').allMatches(s).length;

  static String? _extractAadhaar(String upperText) {
    final reg = RegExp(r'\b\d{4}[-\s]*\d{4}[-\s]*\d{4}\b');
    final match = reg.firstMatch(upperText);
    if (match != null) {
      return match.group(0)?.replaceAll(RegExp(r'\D'), '');
    }
    final relaxed = RegExp(
      r'\b([0-9OILSB]{4})[-\s]+([0-9OILSB]{4})[-\s]+([0-9OILSB]{4})\b',
    ).firstMatch(upperText);
    if (relaxed != null && _digitCount(relaxed.group(0)!) >= 9) {
      return _fixDigitConfusions(
        '${relaxed.group(1)}${relaxed.group(2)}${relaxed.group(3)}',
      );
    }
    return null;
  }

  static String? _extractPan(String upperText) {
    final reg = RegExp(r'\b([A-Z]{5})\s*([0-9]{4})\s*([A-Z])\b');
    final match = reg.firstMatch(upperText);
    if (match != null) {
      return '${match.group(1)}${match.group(2)}${match.group(3)}';
    }

    final regRelaxed = RegExp(r'\b([A-Z]{5})\s*([0-9OILSBZ]{4})\s*([A-Z])\b');
    for (final m in regRelaxed.allMatches(upperText)) {
      final mid = m.group(2)!;
      if (_digitCount(mid) >= 2) {
        return '${m.group(1)}${_fixDigitConfusions(mid)}${m.group(3)}';
      }
    }
    return null;
  }

  static String? _extractDrivingLicence(String upperText) {
    final sarathi = RegExp(
      r'\b([A-Z]{2})[-\s/.]*([0-9OIL]{2})[-\s/.]*([A-Z]?)[-\s/.]*((?:19|20)[0-9OIL]{2})[-\s/.]*([0-9OIL]{4,8})\b',
    ).firstMatch(upperText);
    if (sarathi != null && _digitCount(sarathi.group(0)!) >= 9) {
      final state = sarathi.group(1)!;
      final rto = _fixDigitConfusions(sarathi.group(2)!);
      final series = sarathi.group(3)!;
      final year = _fixDigitConfusions(sarathi.group(4)!);
      final serial = _fixDigitConfusions(sarathi.group(5)!);
      return '$state$rto$series$year$serial';
    }

    final legacySlash = RegExp(
      r'\b([A-Z]{2})[-\s/]+([0-9]{1,2})[-\s/]+([0-9]{4,8})[-\s/]+((?:19|20)?[0-9]{2,4})\b',
    ).firstMatch(upperText);
    if (legacySlash != null) {
      return '${legacySlash.group(1)}${legacySlash.group(2)}${legacySlash.group(3)}${legacySlash.group(4)}';
    }

    for (final line in upperText.split(RegExp(r'[\r\n]+'))) {
      final compact = line.replaceAll(RegExp(r'[\s/.\-:]'), '');
      final m = RegExp(r'([A-Z]{2}[0-9]{2}[A-Z]?[0-9]{9,12})').firstMatch(compact);
      if (m != null) return m.group(1);
    }
    return null;
  }

  static String? _extractVoterId(String upperText) {
    final standard = RegExp(
      r'\b([A-Z]{3})[-\s/]*([0-9]{3,4})[-\s]*([0-9]{3,4})\b',
    );
    for (final m in standard.allMatches(upperText)) {
      final digits = '${m.group(2)}${m.group(3)}';
      if (digits.length == 7) {
        return '${m.group(1)}$digits';
      }
    }

    final legacy = RegExp(r'\b([A-Z]{2})[/\-](\d{2})[/\-](\d{3})[/\-](\d{6,7})\b')
        .firstMatch(upperText);
    if (legacy != null) {
      return '${legacy.group(1)}/${legacy.group(2)}/${legacy.group(3)}/${legacy.group(4)}';
    }

    final relaxed = RegExp(r'\b([A-Z]{3})[-\s/]*([0-9OILSB]{7})\b');
    for (final m in relaxed.allMatches(upperText)) {
      final rawDigits = m.group(2)!;
      if (_digitCount(rawDigits) >= 4) {
        return '${m.group(1)}${_fixDigitConfusions(rawDigits)}';
      }
    }
    return null;
  }

  static String? _extractPassport(String upperText) {
    final labeled = RegExp(
      r'(?:PASSPORT\s*(?:NO|NUMBER)|P\.?\s*NO)[.:\s#-]*([A-Z]{1,2})[-\s]*([0-9OIL]{6,7})\b',
    ).firstMatch(upperText);
    if (labeled != null && _digitCount(labeled.group(2)!) >= 4) {
      return '${labeled.group(1)}${_fixDigitConfusions(labeled.group(2)!)}';
    }

    final mrz = RegExp(
      r'(?:^|\b)([A-Z][0-9OIL]{7})[0-9<CEL]{1,2}IND',
    ).firstMatch(upperText);
    if (mrz != null && _digitCount(mrz.group(1)!) >= 5) {
      final token = mrz.group(1)!;
      return '${token.substring(0, 1)}${_fixDigitConfusions(token.substring(1))}';
    }

    final nonFileLines = upperText
        .split(RegExp(r'[\r\n]+'))
        .where((l) => !l.contains('FILE NO') && !l.contains('FILE NUMBER'))
        .join('\n');

    final direct = RegExp(r'\b([A-Z]{1})[-\s]*([0-9]{7})\b').firstMatch(nonFileLines);
    if (direct != null) {
      return '${direct.group(1)}${direct.group(2)}';
    }

    final twoLetter = RegExp(r'\b([A-Z]{1,2})[-\s]*([0-9]{7})\b').firstMatch(nonFileLines);
    if (twoLetter != null) {
      return '${twoLetter.group(1)}${twoLetter.group(2)}';
    }
    return null;
  }
}
