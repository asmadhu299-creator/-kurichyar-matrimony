import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kurichiyar_matrimony/features/registration/services/registration_payload_builder.dart';
import 'package:kurichiyar_matrimony/features/registration/services/step8_ai_photo_detector.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/step8_photo_authenticity_notice.dart';

/// Builds a PNG with a custom tEXt, iTXt, or zTXt chunk inserted before IEND.
Uint8List _injectPngTextChunk(
  Uint8List pngBytes, {
  required String chunkType,
  required String keyword,
  required String value,
}) {
  final iendStart = pngBytes.length - 12;
  final List<int> payload;
  if (chunkType == 'iTXt') {
    payload = <int>[
      ...utf8.encode(keyword),
      0,
      0,
      0,
      0,
      0,
      ...utf8.encode(value),
    ];
  } else if (chunkType == 'zTXt') {
    final compressed = zlib.encode(utf8.encode(value));
    payload = <int>[
      ...latin1.encode(keyword),
      0,
      0, // zlib compression method
      ...compressed,
    ];
  } else {
    payload = <int>[...latin1.encode(keyword), 0, ...latin1.encode(value)];
  }

  final out = BytesBuilder();
  out.add(pngBytes.sublist(0, iendStart));
  final lenBytes = ByteData(4)..setUint32(0, payload.length, Endian.big);
  out.add(lenBytes.buffer.asUint8List());
  out.add(ascii.encode(chunkType));
  out.add(payload);
  out.add(const [0, 0, 0, 0]);
  out.add(pngBytes.sublist(iendStart));
  return out.toBytes();
}

/// Inserts a JPEG COM (0xFE) or APP1 (0xE1) metadata segment right after SOI.
Uint8List _injectJpegSegment(
  Uint8List jpgBytes, {
  required int markerSecondByte,
  required String textPayload,
}) {
  final payloadBytes = utf8.encode(textPayload);
  final segLen = payloadBytes.length + 2;
  final out = BytesBuilder();
  out.add(jpgBytes.sublist(0, 2)); // SOI: FF D8
  out.add([0xFF, markerSecondByte, (segLen >> 8) & 0xFF, segLen & 0xFF]);
  out.add(payloadBytes);
  out.add(jpgBytes.sublist(2));
  return out.toBytes();
}

/// Builds a minimal valid RIFF WEBP container with an XMP chunk for testing.
Uint8List _buildWebpWithChunk({
  required String fourCc,
  required String payloadText,
}) {
  final chunkData = utf8.encode(payloadText);
  final paddedLen = chunkData.length + (chunkData.length.isOdd ? 1 : 0);
  final totalRiffSize = 4 + 8 + paddedLen;
  final b = BytesBuilder();
  b.add(ascii.encode('RIFF'));
  b.add((ByteData(4)..setUint32(0, totalRiffSize, Endian.little))
      .buffer
      .asUint8List());
  b.add(ascii.encode('WEBP'));
  b.add(ascii.encode(fourCc));
  b.add((ByteData(4)..setUint32(0, chunkData.length, Endian.little))
      .buffer
      .asUint8List());
  b.add(chunkData);
  if (chunkData.length.isOdd) b.addByte(0);
  return b.toBytes();
}

Uint8List _buildPortraitJpeg({
  required int width,
  required int height,
  bool withCameraExif = false,
  String? softwareTag,
  String? descriptionTag,
  String? userCommentTag,
}) {
  final image = img.Image(width: width, height: height);
  final rng = math.Random(108);
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final baseR = 120 + ((math.sin(x * 0.04) * 35).round());
      final baseG = 105 + ((math.cos(y * 0.05) * 30).round());
      final baseB = 95 + (((x + y) % 50) - 25);
      final noise = rng.nextInt(19) - 9;
      image.setPixelRgb(
        x,
        y,
        (baseR + noise).clamp(0, 255),
        (baseG + noise).clamp(0, 255),
        (baseB + noise).clamp(0, 255),
      );
    }
  }

  if (withCameraExif) {
    image.exif.imageIfd[0x010F] = img.IfdValueAscii('Samsung');
    image.exif.imageIfd[0x0110] = img.IfdValueAscii('Galaxy S24');
  }
  if (softwareTag != null) {
    image.exif.imageIfd[0x0131] = img.IfdValueAscii(softwareTag);
  }
  if (descriptionTag != null) {
    image.exif.imageIfd[0x010E] = img.IfdValueAscii(descriptionTag);
  }
  if (userCommentTag != null) {
    image.exif.exifIfd[0x9286] = img.IfdValueUndefined.list([
      ...ascii.encode('ASCII\x00\x00\x00'),
      ...ascii.encode(userCommentTag),
    ]);
  }

  return Uint8List.fromList(img.encodeJpg(image, quality: 90));
}

Uint8List _buildCleanPng({required int width, required int height}) {
  final image = img.Image(width: width, height: height);
  for (int y = 0; y < height; y++) {
    final t = y / math.max(1, height - 1);
    final r = (190 - (t * 40)).round();
    final g = (140 - (t * 30)).round();
    final b = (120 + (t * 35)).round();
    for (int x = 0; x < width; x++) {
      image.setPixelRgb(x, y, r, g, b);
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  group('Step8AiPhotoDetector - Filename, Path & MIME detection', () {
    test('rejects known AI generator filenames and paths immediately', () async {
      final sampleJpg = _buildPortraitJpeg(width: 960, height: 1280);
      const aiNames = [
        'Midjourney_bride_portrait.jpg',
        'ChatGPT Image Dec 14, 2026.png',
        'Gemini_Generated_Image_9x12ab.png',
        'ComfyUI_00014_.png',
        'dalle3_avatar.jpg',
        'stable_diffusion_face.jpg',
        'FaceApp_1734150000.jpg',
        'Remini_enhanced_portrait.jpg',
        'ai_generated_profile.jpg',
        'synthetic_portrait_01.jpg',
      ];

      for (final name in aiNames) {
        final res = await Step8AiPhotoDetector.inspect(
          bytes: sampleJpg,
          fileName: name,
          filePath: '/storage/emulated/0/Download/$name',
        );
        expect(res.isAiGenerated, isTrue, reason: 'Expected AI reject for $name');
        expect(res.isAllowed, isFalse);
        expect(res.errorMessageMl, Step8AiPhotoDetector.kAiGeneratedRejectedMl);
      }
    });

    test('rejects screenshot filenames and folder paths immediately', () async {
      final sampleJpg = _buildPortraitJpeg(width: 960, height: 1280);
      const screenshotPaths = [
        ('Screenshot_20261214_103012.jpg', '/storage/emulated/0/Pictures/Screenshots/Screenshot_20261214_103012.jpg'),
        ('Screen Shot 2026-12-14 at 10.11.png', '/tmp/Screen Shot 2026-12-14 at 10.11.png'),
        ('IMG_0042.png', '/storage/emulated/0/Pictures/Screenshots/IMG_0042.png'),
        ('screencapture_01.jpg', '/Downloads/screencapture_01.jpg'),
        ('SS_20261214_120000.jpg', '/DCIM/SS_20261214_120000.jpg'),
      ];

      for (final pair in screenshotPaths) {
        final res = await Step8AiPhotoDetector.inspect(
          bytes: sampleJpg,
          fileName: pair.$1,
          filePath: pair.$2,
        );
        expect(res.isScreenshot, isTrue, reason: 'Expected screenshot reject for ${pair.$1}');
        expect(res.isAllowed, isFalse);
        expect(res.errorMessageMl, Step8AiPhotoDetector.kScreenshotRejectedMl);
      }
    });

    test('rejects non-photo synthetic MIME types (SVG/GIF)', () async {
      final svgBytes = Uint8List.fromList(utf8.encode('<svg></svg>'));
      final res = await Step8AiPhotoDetector.inspect(
        bytes: svgBytes,
        fileName: 'avatar.svg',
        mimeType: 'image/svg+xml',
      );
      expect(res.isBlocked, isTrue);
      expect(res.errorMessageMl, contains('AI നിർമ്മിത'));
    });

    test('does not false-flag normal camera or Indian name filenames', () async {
      final cleanJpg = _buildPortraitJpeg(width: 960, height: 1280);
      const safeNames = [
        'IMG_20261214_103012.jpg',
        'CAP892174921749.jpg',
        'PXL_20261214_091122.jpg',
        'Saira_Kurichiyan.jpg',
        'Aishwarya_portrait.jpg',
        'Chaitanya_main.jpg',
        'passport_crop.jpg',
      ];

      for (final name in safeNames) {
        final res = await Step8AiPhotoDetector.inspect(
          bytes: cleanJpg,
          fileName: name,
          filePath: '/storage/emulated/0/DCIM/Camera/$name',
          mimeType: 'image/jpeg',
        );
        expect(res.isAllowed, isTrue, reason: 'Should allow $name');
      }
    });
  });

  group('Step8AiPhotoDetector - Metadata, EXIF, XMP, PNG & JPEG chunks', () {
    test('rejects PNG tEXt, zTXt, and C2PA iTXt AI markers', () async {
      final basePng = _buildCleanPng(width: 600, height: 800);
      final sdPng = _injectPngTextChunk(
        basePng,
        chunkType: 'tEXt',
        keyword: 'parameters',
        value: 'Negative prompt: blurry\nSteps: 28, Sampler: DPM++ 2M, CFG scale: 7, Seed: 123',
      );
      expect((await Step8AiPhotoDetector.inspect(bytes: sdPng, fileName: 'IMG_001.png')).isAiGenerated, isTrue);

      final ztxtPng = _injectPngTextChunk(
        basePng,
        chunkType: 'zTXt',
        keyword: 'Software',
        value: 'ComfyUI workflow generator',
      );
      expect((await Step8AiPhotoDetector.inspect(bytes: ztxtPng, fileName: 'IMG_002.png')).isAiGenerated, isTrue);

      final c2paPng = _injectPngTextChunk(
        basePng,
        chunkType: 'iTXt',
        keyword: 'XML:com.adobe.xmp',
        value: '<x:xmpmeta><plus:DigitalSourceType>http://cv.iptc.org/newscodes/digitalsourcetype/trainedAlgorithmicMedia</plus:DigitalSourceType></x:xmpmeta>',
      );
      expect((await Step8AiPhotoDetector.inspect(bytes: c2paPng, fileName: 'photo_1.png')).isAiGenerated, isTrue);
    });

    test('rejects PNG and WebP screenshot metadata markers cleanly', () async {
      final basePng = _buildCleanPng(width: 600, height: 800);
      final macOsShot = _injectPngTextChunk(
        basePng,
        chunkType: 'iTXt',
        keyword: 'XML:com.adobe.xmp',
        value: '<x:xmpmeta kMDItemIsScreenCapture="1"><exif:UserComment>Screenshot</exif:UserComment></x:xmpmeta>',
      );
      final pngRes = await Step8AiPhotoDetector.inspect(bytes: macOsShot, fileName: 'photo.png');
      expect(pngRes.isScreenshot, isTrue);
      expect(pngRes.errorMessageMl, Step8AiPhotoDetector.kScreenshotRejectedMl);

      final webpShot = _buildWebpWithChunk(
        fourCc: 'XMP ',
        payloadText: '<x:xmpmeta tiff:Software="com.samsung.android.app.smartcapture"/>',
      );
      final webpRes = await Step8AiPhotoDetector.inspect(bytes: webpShot, fileName: 'photo.webp');
      expect(webpRes.isScreenshot, isTrue);
    });

    test('rejects JPEG COM, XMP, and EXIF Software/UserComment/Description even if Make exists', () async {
      final jpgWithCamera = _buildPortraitJpeg(
        width: 960,
        height: 1280,
        withCameraExif: true,
      );

      final mjJpg = _injectJpegSegment(
        jpgWithCamera,
        markerSecondByte: 0xFE,
        textPayload: 'Generated with Midjourney v6',
      );
      expect((await Step8AiPhotoDetector.inspect(bytes: mjJpg, fileName: 'photo.jpg')).isAiGenerated, isTrue);

      final fireflyJpg = _injectJpegSegment(
        jpgWithCamera,
        markerSecondByte: 0xE1,
        textPayload: 'http://ns.adobe.com/xap/1.0/ Adobe Firefly Generative Fill',
      );
      expect((await Step8AiPhotoDetector.inspect(bytes: fireflyJpg, fileName: 'photo.jpg')).isAiGenerated, isTrue);

      final aiSoftwareJpg = _buildPortraitJpeg(
        width: 960,
        height: 1280,
        withCameraExif: true,
        softwareTag: 'FaceApp AI Editor',
      );
      expect((await Step8AiPhotoDetector.inspect(bytes: aiSoftwareJpg, fileName: 'IMG_20261214.jpg')).isAiGenerated, isTrue);

      final screenshotExifJpg = _buildPortraitJpeg(
        width: 960,
        height: 1280,
        withCameraExif: true,
        userCommentTag: 'Screenshot',
      );
      final ssRes = await Step8AiPhotoDetector.inspect(
        bytes: screenshotExifJpg,
        fileName: 'IMG_20261214.jpg',
      );
      expect(ssRes.isScreenshot, isTrue);
      expect(ssRes.errorMessageMl, Step8AiPhotoDetector.kScreenshotRejectedMl);
    });
  });

  group('Step8AiPhotoDetector - No Camera Make/Model Gate & Stripped EXIF Safety', () {
    test('allows clean EXIF-stripped real photos across all sizes including 1024x1024 & clean PNG', () async {
      for (final dims in const [
        [1024, 1024],
        [1024, 1536],
        [960, 1280],
        [1200, 1600],
      ]) {
        final strippedJpg = _buildPortraitJpeg(
          width: dims[0],
          height: dims[1],
          withCameraExif: false,
        );
        final res = await Step8AiPhotoDetector.inspect(
          bytes: strippedJpg,
          fileName: 'IMG-20261214-WA0002.jpg',
        );
        expect(res.isAllowed, isTrue, reason: 'Clean stripped JPEG ${dims[0]}x${dims[1]} must pass');
      }

      final cleanPng = _buildCleanPng(width: 600, height: 800);
      final pngRes = await Step8AiPhotoDetector.inspect(
        bytes: cleanPng,
        fileName: 'portrait_clean.png',
      );
      expect(pngRes.isAllowed, isTrue);
    });
  });

  group('Step 8 Warning Notice & Review Status', () {
    testWidgets('Step8PhotoAuthenticityNotice displays Malayalam AI/screenshot notice & Pending Review without overflow at 320px', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: Step8PhotoAuthenticityNotice(
                reviewStatus: 'pending_review',
                hasUploadedPhoto: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('യഥാർത്ഥ ഫോട്ടോ നിർബന്ധമാണ്'), findsOneWidget);
      expect(find.textContaining('AI നിർമ്മിത ഫോട്ടോകൾ'), findsOneWidget);
      expect(find.textContaining('സ്ക്രീൻഷോട്ടുകൾ'), findsOneWidget);
      expect(find.textContaining('Pending Review'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('RegistrationPayloadBuilder sets photo_review_status to pending_review', () {
      final payload = RegistrationPayloadBuilder.buildCoreProfileData(
        uid: 'user@example.com',
        profileEmail: 'user@example.com',
        phone: '+919999999999',
        fullName: 'Test Member',
        age: 26,
        dob: DateTime(2000, 1, 1),
        photoUrl: 'https://example.com/photo.jpg',
        idDocumentUrl: 'https://example.com/id.jpg',
        idType: 'Aadhaar',
        idNumber: '',
        gender: 'Female',
        maritalStatus: 'first',
        primaryTharavadu: 'Tharavadu',
        motherTharavadu: 'Mother',
        fatherTharavadu: 'Father',
        motherClanId: 1,
        fatherClanId: 2,
        houseName: 'House',
        fatherName: 'Father',
        motherName: 'Mother',
        isFatherDeceased: false,
        isMotherDeceased: false,
        isOutOfCaste: false,
        hasFamilyRestriction: false,
        restrictedClanIds: const [],
        restrictedClanNames: const [],
        bandhuList: const [],
        panthiList: const [],
        guardianPhone: '+919999999999',
        height: '160',
        weight: '55',
        bloodGroup: 'O+',
        physicalStatus: 'Normal',
        educationLevel: 'Graduate',
        educationSubClass: null,
        educationOther: '',
        careerSector: 'Private Job',
        careerDetail: 'Engineer',
        pincode: '670645',
        district: 'Wayanad',
        taluk: 'Mananthavady',
        panchayath: 'Thavinhal',
        postOffice: 'Thavinhal',
        digipin: '4P3-2K1-9988',
      );
      expect(payload['photo_review_status'], 'pending_review');
      expect(payload['photo_moderation_status'], 'pending_review');
      expect(payload['photo_status'], 'pending_review');
    });
  });
}
