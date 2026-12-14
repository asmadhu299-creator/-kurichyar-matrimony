import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kurichiyar_matrimony/features/registration/services/step8_passport_photo_helper.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/step8_passport_crop_dialog.dart';

Uint8List _buildTexturedPortraitPng({
  required int width,
  required int height,
  bool highEntropy = false,
}) {
  final image = img.Image(width: width, height: height);
  final rng = math.Random(42);
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      if (highEntropy) {
        image.setPixelRgb(
          x,
          y,
          rng.nextInt(256),
          rng.nextInt(256),
          rng.nextInt(256),
        );
      } else {
        final wave = ((math.sin(x * 0.08) + math.cos(y * 0.08)) * 40).round();
        final r = (150 + wave).clamp(0, 255);
        final g = (120 + (y % 40)).clamp(0, 255);
        final b = (110 + (x % 35)).clamp(0, 255);
        image.setPixelRgb(x, y, r, g, b);
      }
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  group('Step8PassportPhotoHelper', () {
    test('maps InteractiveViewer pan/zoom to exact normalized face box', () {
      final centered = Step8PassportPhotoHelper.computeNormalizedCropRect(
        imageWidth: 1000,
        imageHeight: 1000,
        viewportWidth: 280,
        viewportHeight: 360,
        scale: 1.0,
        translateX: -40.0,
        translateY: 0.0,
      );
      expect(centered.top, closeTo(0.0, 0.01));
      expect(centered.height, closeTo(1.0, 0.01));
      expect(centered.width, closeTo(3.5 / 4.5, 0.01));

      final zoomed = Step8PassportPhotoHelper.computeNormalizedCropRect(
        imageWidth: 1000,
        imageHeight: 1000,
        viewportWidth: 280,
        viewportHeight: 360,
        scale: 2.0,
        translateX: -160.0,
        translateY: -40.0,
      );
      expect(zoomed.left, greaterThan(0.15));
      expect(zoomed.width, lessThan(0.5));
      expect(zoomed.height, closeTo(0.5, 0.02));
    });

    test('encodes cropped passport photo strictly <= 200 KB with crisp size', () async {
      final noisyPortrait = _buildTexturedPortraitPng(
        width: 1100,
        height: 1400,
        highEntropy: true,
      );
      final encoded = await Step8PassportPhotoHelper.cropAndEncodePassportBytes(
        noisyPortrait,
        cropLeft: 0.2,
        cropTop: 0.1,
        cropWidth: 0.56,
        cropHeight: 0.56 * (4.5 / 3.5) * (1100 / 1400),
      );
      expect(encoded.bytes.length, lessThanOrEqualTo(200 * 1024));
      expect(encoded.width, greaterThanOrEqualTo(300));
      expect(encoded.width / encoded.height, closeTo(3.5 / 4.5, 0.03));

      final naturalTextured = _buildTexturedPortraitPng(
        width: 1200,
        height: 1500,
        highEntropy: false,
      );
      final naturalResult =
          await Step8PassportPhotoHelper.cropAndEncodePassportBytes(
        naturalTextured,
        cropLeft: 0.15,
        cropTop: 0.1,
        cropWidth: 0.7,
        cropHeight: 0.72,
      );
      expect(naturalResult.bytes.length, lessThanOrEqualTo(200 * 1024));
      expect(naturalResult.width, greaterThanOrEqualTo(420));
    });
  });

  group('Step8PassportCropDialog widget', () {
    testWidgets('renders ഫോട്ടോ ക്രോപ്പ് ചെയ്യുക modal and outputs selection on confirm', (
      tester,
    ) async {
      final samplePng = _buildTexturedPortraitPng(
        width: 600,
        height: 800,
        highEntropy: false,
      );
      Step8CropSelection? selection;
      Step8CropSelection? cancelledSelection;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  ElevatedButton(
                    onPressed: () async {
                      cancelledSelection = await Step8PassportCropDialog.show(
                        context,
                        sourceBytes: samplePng,
                      );
                    },
                    child: const Text('OpenCancel'),
                  ),
                  ElevatedButton(
                    onPressed: () async {
                      selection = await Step8PassportCropDialog.show(
                        context,
                        sourceBytes: samplePng,
                      );
                    },
                    child: const Text('Crop'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // 1. Cancel does not return a crop selection (no post-crop upload)
      await tester.tap(find.text('OpenCancel'));
      await tester.pump();
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      expect(find.text('ഫോട്ടോ ക്രോപ്പ് ചെയ്യുക'), findsOneWidget);
      await tester.tap(find.text('റദ്ദാക്കുക'));
      await tester.pumpAndSettle();
      expect(cancelledSelection, isNull);

      // 2. Confirming crop returns selection & encodes <= 200 KB passport JPEG
      await tester.tap(find.text('Crop'));
      await tester.pump();
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();

      expect(find.text('ഫോട്ടോ ക്രോപ്പ് ചെയ്യുക'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('ക്രോപ്പ് ചെയ്യുക'));
      await tester.pumpAndSettle();

      expect(selection, isNotNull);
      final encoded = await tester.runAsync(
        () => Step8PassportPhotoHelper.cropFromSelection(selection!),
      );
      expect(encoded, isNotNull);
      expect(encoded!.bytes.length, lessThanOrEqualTo(200 * 1024));
      expect(encoded.width / encoded.height, closeTo(3.5 / 4.5, 0.03));
    });
  });
}
