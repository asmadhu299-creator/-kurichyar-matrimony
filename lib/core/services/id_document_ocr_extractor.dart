/// Robust OCR text extraction rules for Aadhaar, PAN, Driving Licence, Passport, Voter ID, and Bank Passbook.
class IdDocumentOcrExtractor {
  static String? extractIdNumber(String rawText, String idType) {
    if (rawText.trim().isEmpty) return null;
    final upperText = rawText.toUpperCase();
    final cleanType = idType.trim().toLowerCase();

    // 1. Aadhaar Card
    if (cleanType.contains('aadhaar') || cleanType.contains('ആധാർ')) {
      final reg = RegExp(r'\b\d{4}[-\s]?\d{4}[-\s]?\d{4}\b');
      final match = reg.firstMatch(upperText);
      if (match != null) {
        return match.group(0)?.replaceAll(RegExp(r'\D'), '');
      }
    }

    // 2. PAN Card
    if (cleanType.contains('pan') || cleanType.contains('പാൻ')) {
      // Direct PAN format: 5 letters + 4 digits + 1 letter
      final reg = RegExp(r'\b[A-Z]{5}[0-9]{4}[A-Z]{1}\b');
      final match = reg.firstMatch(upperText);
      if (match != null) return match.group(0);

      // Relaxed PAN match handling OCR letter/digit misreads (e.g., O for 0)
      final regRelaxed = RegExp(r'[A-Z]{5}[0-9OIL]{4}[A-Z]{1}');
      final matchRelaxed = regRelaxed.firstMatch(upperText);
      if (matchRelaxed != null) {
        final rawPan = matchRelaxed.group(0)!;
        final prefix = rawPan.substring(0, 5);
        var middle = rawPan.substring(5, 9);
        final suffix = rawPan.substring(9);
        middle = middle.replaceAll('O', '0').replaceAll('I', '1').replaceAll('L', '1');
        return '$prefix$middle$suffix';
      }
    }

    // 3. Driving Licence
    if (cleanType.contains('driving') || cleanType.contains('licence') || cleanType.contains('ലൈസൻസ്')) {
      // Matches Kerala/India DL with slashes, dashes, or spaces (e.g. KL11 20200012345 or KL-11/2020/0012345)
      final regDl = RegExp(r'\b[A-Z]{2}[-\s/]?\d{2}[-\s/]?\d{4}[-\s/]?\d{7}\b');
      final matchDl = regDl.firstMatch(upperText);
      if (matchDl != null) {
        return matchDl.group(0)?.replaceAll(RegExp(r'[\s/-]'), '');
      }

      // Generic 15-character DL pattern
      final regDlGeneric = RegExp(r'[A-Z]{2}\d{13}');
      final matchGeneric = regDlGeneric.firstMatch(upperText.replaceAll(RegExp(r'[\s/-]'), ''));
      if (matchGeneric != null) return matchGeneric.group(0);
    }

    // 4. Voter ID
    if (cleanType.contains('voter') || cleanType.contains('വോട്ടർ')) {
      final regVoter = RegExp(r'\b[A-Z]{3}[-\s/]?[0-9]{7}\b');
      final matchVoter = regVoter.firstMatch(upperText);
      if (matchVoter != null) {
        return matchVoter.group(0)?.replaceAll(RegExp(r'[\s/-]'), '');
      }
    }

    // 5. Passport
    if (cleanType.contains('passport') || cleanType.contains('പാസ്പോർട്ട്')) {
      final regPassport = RegExp(r'\b[A-Z]{1}[-\s]?[0-9]{7}\b');
      final matchPassport = regPassport.firstMatch(upperText);
      if (matchPassport != null) {
        return matchPassport.group(0)?.replaceAll(RegExp(r'[\s-]'), '');
      }
    }

    // 6. Bank Passbook
    if (cleanType.contains('passbook') || cleanType.contains('bank') || cleanType.contains('പാസ്ബുക്ക്')) {
      final regAcc = RegExp(r'\b\d{9,18}\b');
      final matchAcc = regAcc.firstMatch(upperText);
      if (matchAcc != null) return matchAcc.group(0);
    }

    return null;
  }
}
