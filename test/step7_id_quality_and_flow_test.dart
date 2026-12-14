import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kurichiyar_matrimony/core/services/id_auto_capture_detector.dart';
import 'package:kurichiyar_matrimony/core/services/id_image_quality_analyzer.dart';
import 'package:kurichiyar_matrimony/core/services/id_verification_calculator.dart';
import 'package:kurichiyar_matrimony/features/registration/services/id_camera_crop_helper.dart';
import 'package:kurichiyar_matrimony/features/registration/services/step7_id_processing_helper.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/id_verification_status_card.dart';

Uint8List _buildSyntheticCardPng({
  required bool blurry,
  int fillRgb = 240,
  bool drawSharpLines = true,
}) {
  final canvas = img.Image(width: 320, height: 200);
  img.fill(canvas, color: img.ColorRgb8(fillRgb, fillRgb, fillRgb));
  if (drawSharpLines) {
    for (int y = 20; y < 180; y += 16) {
      img.fillRect(
        canvas,
        x1: 24,
        y1: y,
        x2: 296,
        y2: y + 5,
        color: img.ColorRgb8(20, 30, 50),
      );
    }
  }
  final output = blurry ? img.gaussianBlur(canvas, radius: 10) : canvas;
  return Uint8List.fromList(img.encodePng(output));
}

void main() {
  group('IdImageQualityAnalyzer clarity & low-light flash', () {
    test('accepts crisp high-contrast card image and rejects blurry image', () async {
      final sharpBytes = _buildSyntheticCardPng(blurry: false);
      final sharpResult = await IdImageQualityAnalyzer.analyzeBytes(sharpBytes);
      expect(sharpResult.isClear, isTrue);
      expect(sharpResult.issueCode, 'clear');

      final blurryBytes = _buildSyntheticCardPng(blurry: true);
      final blurryResult = await IdImageQualityAnalyzer.analyzeBytes(blurryBytes);
      expect(blurryResult.isClear, isFalse);
      expect(blurryResult.issueCode, 'blurry');
    });

    test('rejects pitch-dark and glare-washed overexposed images', () async {
      final darkBytes = _buildSyntheticCardPng(
        blurry: false,
        fillRgb: 10,
        drawSharpLines: false,
      );
      final darkResult = await IdImageQualityAnalyzer.analyzeBytes(darkBytes);
      expect(darkResult.isClear, isFalse);
      expect(darkResult.issueCode, 'too_dark');

      final glareBytes = _buildSyntheticCardPng(
        blurry: false,
        fillRgb: 252,
        drawSharpLines: false,
      );
      final glareResult = await IdImageQualityAnalyzer.analyzeBytes(glareBytes);
      expect(glareResult.isClear, isFalse);
      expect(glareResult.issueCode, 'overexposed');
    });

    test('detects dark-room ambient plane brightness for auto flash', () {
      final dimPlane = Uint8List.fromList(List<int>.filled(512, 32));
      final brightPlane = Uint8List.fromList(List<int>.filled(512, 165));

      expect(
        IdImageQualityAnalyzer.isLowLight(
          IdImageQualityAnalyzer.estimateLumaFromPlaneBytes(dimPlane),
        ),
        isTrue,
      );
      expect(
        IdImageQualityAnalyzer.isLowLight(
          IdImageQualityAnalyzer.estimateLumaFromPlaneBytes(brightPlane),
        ),
        isFalse,
      );
    });
  });

  group('Step7IdProcessingHelper.resolveNumberForNewDocument', () {
    test('clears previous Aadhaar number and fills newly uploaded PAN', () {
      final res = Step7IdProcessingHelper.resolveNumberForNewDocument(
        existingText: '000000000001',
        hasManuallyEdited: true,
        lastAutoFilledNumber: '000000000001',
        detectedType: 'PAN Card',
        extractedNumber: 'ABCDE0001F',
      );
      expect(res.shouldUpdateText, isTrue);
      expect(res.nextNumber, 'ABCDE0001F');
    });

    test('clears mismatched number even if new card digits were unreadable', () {
      final res = Step7IdProcessingHelper.resolveNumberForNewDocument(
        existingText: '000000000001',
        hasManuallyEdited: false,
        lastAutoFilledNumber: '000000000001',
        detectedType: 'Voter ID',
        extractedNumber: null,
      );
      expect(res.shouldUpdateText, isTrue);
      expect(res.nextNumber, isEmpty);
    });

    test('preserves manual edit matching current card when new OCR is empty', () {
      final res = Step7IdProcessingHelper.resolveNumberForNewDocument(
        existingText: 'ABCDE0001G',
        hasManuallyEdited: true,
        lastAutoFilledNumber: 'ABCDE0001F',
        detectedType: 'PAN Card',
        extractedNumber: null,
      );
      expect(res.shouldUpdateText, isFalse);
      expect(res.nextNumber, 'ABCDE0001G');
    });
  });

  group('IdVerificationCalculator & status card', () {
    test('calculates combined score from photo clarity, OCR, and number', () {
      const clarity = IdImageClarityResult(
        isClear: true,
        sharpnessScore: 180,
        meanBrightness: 140,
        contrastStdDev: 52,
        clarityScore: 95,
        issueCode: 'clear',
        messageMl: 'ok',
      );

      final matched = IdVerificationCalculator.evaluate(
        clarity: clarity,
        selectedIdType: 'PAN Card',
        detectedIdType: 'PAN Card',
        extractedNumber: 'ABCDE0001F',
        enteredNumber: 'ABCDE0001F',
        rawOcrText: 'INCOME TAX DEPARTMENT ABCDE0001F',
        photoByteLength: 45000,
      );
      expect(matched.statusCode, 'matched_verified');
      expect(matched.overallScore, greaterThanOrEqualTo(90));
      expect(matched.numberMatchesPhoto, isTrue);

      final optionalBlank = IdVerificationCalculator.evaluate(
        clarity: clarity,
        selectedIdType: 'PAN Card',
        detectedIdType: 'PAN Card',
        extractedNumber: null,
        enteredNumber: '',
        rawOcrText: 'INCOME TAX DEPARTMENT',
        photoByteLength: 45000,
      );
      expect(optionalBlank.statusCode, 'photo_only');
      expect(optionalBlank.overallScore, greaterThan(50));
    });

    testWidgets('renders IdVerificationStatusCard without overflow on narrow screen', (
      tester,
    ) async {
      const summary = IdVerificationSummary(
        overallScore: 95,
        clarityScore: 92,
        numberMatchesPhoto: true,
        formatValid: true,
        cardTypeMatched: true,
        statusCode: 'matched_verified',
        labelMl: 'പരിശോധന സ്കോർ: 95% (ഫോട്ടോയും നമ്പറും ഒത്തുചേർന്നു ✓)',
        labelEn: 'Verification Score: 95% (Photo & ID number matched ✓)',
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 280,
              child: IdVerificationStatusCard(summary: summary),
            ),
          ),
        ),
      );
      expect(find.textContaining('95%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Zero-tap IdAutoCaptureDetector & IdCameraCropHelper', () {
    test('detects sharp steady card in preview ROI after consecutive frame', () {
      const w = 320;
      const h = 240;
      final blankPlane = Uint8List.fromList(List<int>.filled(w * h, 140));
      final blankEval = IdAutoCaptureDetector.evaluatePreviewPlane(
        planeBytes: blankPlane,
        width: w,
        height: h,
        bytesPerRow: w,
      );
      expect(blankEval.hasCardSignal, isFalse);
      expect(blankEval.readyForAutoCapture, isFalse);

      final cardPlane = Uint8List(w * h);
      for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
          final isStripe = ((x ~/ 8) + (y ~/ 8)).isEven;
          cardPlane[y * w + x] = isStripe ? 225 : 40;
        }
      }
      final frame1 = IdAutoCaptureDetector.evaluatePreviewPlane(
        planeBytes: cardPlane,
        width: w,
        height: h,
        bytesPerRow: w,
      );
      expect(frame1.hasCardSignal, isTrue);
      expect(frame1.isSteady, isFalse);

      final frame2 = IdAutoCaptureDetector.evaluatePreviewPlane(
        planeBytes: cardPlane,
        width: w,
        height: h,
        bytesPerRow: w,
        previousSignature: frame1.roiSignature,
      );
      expect(frame2.hasCardSignal, isTrue);
      expect(frame2.isSteady, isTrue);
      expect(frame2.readyForAutoCapture, isTrue);

      final movedPlane = Uint8List(w * h);
      for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
          final isStripe = (((x + 8) ~/ 8) + (y ~/ 8)).isEven;
          movedPlane[y * w + x] = isStripe ? 225 : 40;
        }
      }
      final movedEval = IdAutoCaptureDetector.evaluatePreviewPlane(
        planeBytes: movedPlane,
        width: w,
        height: h,
        bytesPerRow: w,
        previousSignature: frame1.roiSignature,
      );
      expect(movedEval.isSteady, isFalse);
      expect(movedEval.readyForAutoCapture, isFalse);
    });

    test('trims outer dark background cleanly while preserving card bounds', () async {
      final scene = img.Image(width: 400, height: 320);
      img.fill(scene, color: img.ColorRgb8(18, 22, 28));
      img.fillRect(
        scene,
        x1: 70,
        y1: 75,
        x2: 330,
        y2: 245,
        color: img.ColorRgb8(240, 244, 248),
      );
      final rawPng = Uint8List.fromList(img.encodePng(scene));
      final croppedBytes = await IdCameraCropHelper.cropBytesToCardFrame(
        rawPng,
        allowCenterFallback: false,
      );
      expect(croppedBytes, isNotNull);
      final croppedImg = img.decodeImage(croppedBytes!);
      expect(croppedImg, isNotNull);
      expect(croppedImg!.width, lessThan(340));
      expect(croppedImg.height, lessThan(240));
      expect(croppedImg.width, greaterThanOrEqualTo(240));
    });
  });
}
