import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/services/id_document_ocr_extractor.dart';
import 'package:kurichiyar_matrimony/features/registration/services/registration_localizer.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/id_detected_card_badge.dart';

void main() {
  group('IdDocumentOcrExtractor.extractIdNumber', () {
    test('extracts Aadhaar digits with spaces or hyphens', () {
      expect(
        IdDocumentOcrExtractor.extractIdNumber(
          'GOVERNMENT OF INDIA\n0000  0000 0001',
          'Aadhaar Card',
        ),
        '000000000001',
      );
    });

    test('extracts PAN Card with spaces or OCR digit confusions', () {
      expect(
        IdDocumentOcrExtractor.extractIdNumber(
          'INCOME TAX DEPARTMENT\nABCDE 0001 F',
          'PAN Card',
        ),
        'ABCDE0001F',
      );
      expect(
        IdDocumentOcrExtractor.extractIdNumber(
          'PERMANENT ACCOUNT NUMBER\nABCDE00O1F',
          'PAN Card',
        ),
        'ABCDE0001F',
      );
    });

    test('extracts Driving Licence across Sarathi, legacy, and US/UK labels', () {
      expect(
        IdDocumentOcrExtractor.extractIdNumber(
          'DRIVING LICENCE\nKL-00/2020/0000001',
          'Driving Licence',
        ),
        'KL0020200000001',
      );
      expect(
        IdDocumentOcrExtractor.extractIdNumber(
          'DL NO: KL00 20200000001',
          'Driving License',
        ),
        'KL0020200000001',
      );
      expect(
        IdDocumentOcrExtractor.extractIdNumber(
          'KL/00/000001/2018',
          'Driving Licence',
        ),
        'KL000000012018',
      );
    });

    test('extracts Voter ID across standard, spaced, and legacy slash EPIC', () {
      expect(
        IdDocumentOcrExtractor.extractIdNumber(
          'ELECTION COMMISSION OF INDIA\nXYZ 0000001',
          'Voter ID',
        ),
        'XYZ0000001',
      );
      expect(
        IdDocumentOcrExtractor.extractIdNumber(
          'EPIC XYZ000 0001',
          'Voter ID',
        ),
        'XYZ0000001',
      );
      expect(
        IdDocumentOcrExtractor.extractIdNumber(
          'KL/00/000/000001',
          'Voter ID',
        ),
        'KL/00/000/000001',
      );
    });

    test('extracts Passport from label, MRZ, or body while skipping File No', () {
      expect(
        IdDocumentOcrExtractor.extractIdNumber(
          'REPUBLIC OF INDIA\nFILE NO: CO0000001\nPASSPORT NO: Z 0000001',
          'Passport',
        ),
        'Z0000001',
      );
      expect(
        IdDocumentOcrExtractor.extractIdNumber(
          'P<INDSAMPLE<<USER<<<<<<<<<<<<<<<<<<<<<<<<<<<\nZ0000001<9IND9001011M3001010<<<<<<<<<<<<<<<0',
          'Passport',
        ),
        'Z0000001',
      );
    });
  });

  group('Card type detection without mismatch blocking', () {
    test('detects Aadhaar when uploaded despite PAN dropdown selection', () {
      final result = IdDocumentOcrExtractor.inspectDocument(
        'UNIQUE IDENTIFICATION AUTHORITY OF INDIA\nMERA AADHAAR\n0000 0000 0001',
        preferredType: 'PAN Card',
      );
      expect(result.detectedType, 'Aadhaar Card');
      expect(result.number, '000000000001');
    });

    test('prioritizes PAN header over random 12-digit numbers', () {
      final result = IdDocumentOcrExtractor.inspectDocument(
        'INCOME TAX DEPARTMENT\nPERMANENT ACCOUNT NUMBER\n1111 2222 3333\nABCDE0001F',
        preferredType: 'Aadhaar Card',
      );
      expect(result.detectedType, 'PAN Card');
      expect(result.number, 'ABCDE0001F');
    });

    test('identifies Aadhaar even when digits are blurry/illegible', () {
      final result = IdDocumentOcrExtractor.inspectDocument(
        'UNIQUE IDENTIFICATION AUTHORITY OF INDIA\nAADHAAR',
        preferredType: 'Driving Licence',
      );
      expect(result.detectedType, 'Aadhaar Card');
      expect(result.number, isNull);
    });

    test('detects explicit card type via extractWithFallbackType wrapper', () {
      final result = IdDocumentOcrExtractor.extractWithFallbackType(
        'INCOME TAX DEPARTMENT\nPERMANENT ACCOUNT NUMBER\nABCDE0001F',
        'Aadhaar Card',
      );
      expect(result.number, 'ABCDE0001F');
      expect(result.detectedType, 'PAN Card');
    });

    test('preserves manual user edits and allows fill when untouched or cleared', () {
      expect(
        IdDocumentOcrExtractor.shouldAutoFillExtractedNumber(
          hasManuallyEdited: false,
          currentText: '',
          extractedNumber: 'ABCDE0001F',
        ),
        isTrue,
      );
      expect(
        IdDocumentOcrExtractor.shouldAutoFillExtractedNumber(
          hasManuallyEdited: true,
          currentText: 'ABCDE0002G',
          extractedNumber: 'ABCDE0001F',
        ),
        isFalse,
      );
      expect(
        IdDocumentOcrExtractor.shouldAutoFillExtractedNumber(
          hasManuallyEdited: true,
          currentText: '',
          extractedNumber: 'ABCDE0001F',
        ),
        isTrue,
      );
    });
  });

  group('Step 7 allowed note & detected card badge widget', () {
    testWidgets('shows bracketed allowed cards note and detected card badge', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              child: Column(
                children: [
                  Text(RegistrationLocalizer.allowedIdCardsNote),
                  IdDetectedCardBadge(
                    detectedType: 'Aadhaar Card',
                    selectedType: 'PAN Card',
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(
        find.text(
          '(ആധാർ കാർഡ്, പാൻ കാർഡ്, ഡ്രൈവിംഗ് ലൈസൻസ്, വോട്ടർ ഐഡി, പാസ്പോർട്ട് ഇവ മാത്രമേ പറ്റൂ)',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Aadhaar Card'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
