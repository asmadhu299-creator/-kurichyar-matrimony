import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

class PhotoValidationResult {
  final bool isValid;
  final String? errorMessageMl;
  final String? errorMessageEn;

  const PhotoValidationResult({
    required this.isValid,
    this.errorMessageMl,
    this.errorMessageEn,
  });

  static const PhotoValidationResult success =
      PhotoValidationResult(isValid: true);

  static PhotoValidationResult failure(String messageMl, [String? messageEn]) =>
      PhotoValidationResult(
        isValid: false,
        errorMessageMl: messageMl,
        errorMessageEn: messageEn ?? 'Photo validation failed.',
      );

  String getLocalizedMessage(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode.toLowerCase();
    if (code == 'en') {
      return errorMessageEn ?? errorMessageMl ?? 'Photo validation failed.';
    }
    return errorMessageMl ?? 'പ്രൊഫൈൽ ഫോട്ടോ വാലിഡേഷൻ പരാജയപ്പെട്ടു.';
  }
}

class PhotoQualityValidatorService {
  PhotoQualityValidatorService._();
  static final PhotoQualityValidatorService instance =
      PhotoQualityValidatorService._();

  static const String kTextBlockedMl =
      'ഫോട്ടോയിലോ പശ്ചാത്തലത്തിലോ ഫോൺ നമ്പർ, ഇൻസ്റ്റാഗ്രാം ഐഡി, അല്ലെങ്കിൽ വാഹനം എന്നിവ പാടില്ല.';
  static const String kTextBlockedEn =
      'Photos or backgrounds containing phone numbers, Instagram IDs, or vehicles are not allowed.';

  static const String kFaceNotClearMl =
      'മുഖം വ്യക്തമായി കാണുന്നില്ല. മാസ്ക്, ഹെൽമെറ്റ്, കറുത്ത കണ്ണട എന്നിവ ഒഴിവാക്കി നേരെ നോക്കുന്ന ചിത്രം നൽകുക.';
  static const String kFaceNotClearEn =
      'Face is not clearly visible. Please face straight without mask, helmet, or dark eyewear.';

  static const String kFarAwayDistantMl =
      'അകലെയുള്ള അല്ലെങ്കിൽ വ്യക്തതയില്ലാത്ത ഫോട്ടോ സ്വീകരിക്കില്ല. പ്രൊഫൈലിനായി മുഖവും തോൾഭാഗവും വ്യക്തമായി കാണുന്ന ക്ലോസപ്പ് / ഹാഫ് സൈസ് ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുക.';
  static const String kFarAwayDistantEn =
      'Far-away or distant photos are not permitted. Please upload a clear close-up or half-size face portrait.';

  static const String kFeaturesObscuredMl =
      'മുഖത്തിന്റെ കണ്ണ്, മൂക്ക്, ചുണ്ട് എന്നീ സവിശേഷതകൾ വ്യക്തമായി കാണുന്നില്ല. മാസ്ക്, കണ്ണട, തലമുടി മറഞ്ഞ ചിത്രങ്ങൾ എന്നിവ ഒഴിവാക്കുക.';
  static const String kFeaturesObscuredEn =
      'Facial features (eyes, nose, mouth) are not clearly recognizable. Please upload an unobscured clear portrait.';

  // Static legacy aliases for backward compatibility across the app
  static const String kFaceNotClearMsg = kFaceNotClearMl;
  static const String kMultipleFacesMsg = kMultipleFacesMl;
  static const String kTextBlockedMsg = kTextBlockedMl;
  static const String kFullLengthMissingMsg =
      'ഒരു ഫുൾ സൈസ് ഫോട്ടോ നിർബന്ധമാണ്. ഫുൾ ഫോട്ടോ അപ്ലോഡ് ചെയ്യാതെ പ്രൊഫൈൽ സേവ് ചെയ്യാൻ കഴിയില്ല.';
  static const String kFullLengthPoseErrorMsg = kPoseErrorMl;

  static const String kMultipleFacesMl =
      'ഫോട്ടോയിൽ ഒന്നിൽ കൂടുതൽ ആളുകൾ പാടില്ല. നിങ്ങളുടെ മാത്രം ചിത്രം നൽകുക.';
  static const String kMultipleFacesEn =
      'Only one person is allowed in the photo. Group photos or photos with multiple people are not allowed.';

  static const String kPoseErrorMl =
      'ദയവായി നേരെ ക്യാമറയിലേക്ക് നോക്കുന്ന വ്യക്തമായ ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുക.';
  static const String kPoseErrorEn =
      'Please upload a clear front-facing portrait photo.';

  /// Validates a photo for multi-person, optional text/vehicle OCR, and face clarity/pose before upload
  Future<PhotoValidationResult> validateProfilePhoto(
    File file, {
    bool isFullLength = false,
    bool checkTextOcr = true,
  }) async {
    try {
      final inputImage = InputImage.fromFile(file);

      // 1. Optional Text, Vehicle & Contact Details Blocker (OCR)
      if (checkTextOcr) {
        final textCheck = await _checkTextAndContacts(inputImage);
        if (!textCheck.isValid) {
          return textCheck;
        }
      }

      if (isFullLength) {
        return await validateFullLengthPhoto(file, inputImage: inputImage);
      }

      // 2. Single Person, Face Clarity, Obstruction, and Orientation Check
      final faceCheck = await _checkFaceClarity(inputImage, isFullLength: false);
      if (!faceCheck.isValid) {
        return faceCheck;
      }

      return PhotoValidationResult.success;
    } catch (e) {
      debugPrint('PhotoQualityValidator note: $e');
      return PhotoValidationResult.success;
    }
  }

  /// Verifies Full-Length Photo Ratio and Pose Detection
  Future<PhotoValidationResult> validateFullLengthPhoto(
    File file, {
    InputImage? inputImage,
  }) async {
    try {
      final image = inputImage ?? InputImage.fromFile(file);

      try {
        final bytes = await file.readAsBytes();
        final decodedImage = await decodeImageFromList(bytes);
        final width = decodedImage.width;
        final height = decodedImage.height;

        if (width >= height || (height / width) < 1.15) {
          return PhotoValidationResult.failure(kPoseErrorMl, kPoseErrorEn);
        }
      } catch (dimErr) {
        debugPrint('Dimension check fallback note: $dimErr');
      }

      final poseCheck = await _checkPoseDetection(image);
      if (!poseCheck.isValid) {
        return poseCheck;
      }

      final faceCheck = await _checkFaceClarity(image, isFullLength: true);
      if (!faceCheck.isValid) {
        return faceCheck;
      }

      return PhotoValidationResult.success;
    } catch (e) {
      debugPrint('validateFullLengthPhoto note: $e');
      return PhotoValidationResult.success;
    }
  }

  /// Pose Detection: verifies body landmarks
  Future<PhotoValidationResult> _checkPoseDetection(InputImage inputImage) async {
    PoseDetector? poseDetector;
    try {
      final options = PoseDetectorOptions(
        mode: PoseDetectionMode.single,
        model: PoseDetectionModel.accurate,
      );
      poseDetector = PoseDetector(options: options);
      final List<Pose> poses = await poseDetector.processImage(inputImage);

      if (poses.isEmpty) {
        return PhotoValidationResult.failure(kPoseErrorMl, kPoseErrorEn);
      }

      final pose = poses.first;
      final leftShoulder = pose.landmarks[PoseLandmarkType.leftShoulder];
      final rightShoulder = pose.landmarks[PoseLandmarkType.rightShoulder];
      final leftHip = pose.landmarks[PoseLandmarkType.leftHip];
      final rightHip = pose.landmarks[PoseLandmarkType.rightHip];

      final hasShoulder = (leftShoulder != null && leftShoulder.likelihood > 0.3) ||
          (rightShoulder != null && rightShoulder.likelihood > 0.3);
      final hasHip = (leftHip != null && leftHip.likelihood > 0.3) ||
          (rightHip != null && rightHip.likelihood > 0.3);

      if (!hasShoulder || !hasHip) {
        return PhotoValidationResult.failure(kPoseErrorMl, kPoseErrorEn);
      }

      return PhotoValidationResult.success;
    } catch (e) {
      debugPrint('Pose detection error: $e');
      return PhotoValidationResult.success;
    } finally {
      poseDetector?.close();
    }
  }

  /// Scans for phone numbers, social media handles, and vehicle registration numbers
  Future<PhotoValidationResult> _checkTextAndContacts(InputImage inputImage) async {
    TextRecognizer? textRecognizer;
    try {
      textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final RecognizedText recognizedText =
          await textRecognizer.processImage(inputImage);

      final fullText = recognizedText.text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

      if (fullText.isEmpty) {
        return PhotoValidationResult.success;
      }

      // 1. Phone number check: 10 or more digits
      final digitsOnly = fullText.replaceAll(RegExp(r'[^\d]'), '');
      if (digitsOnly.length >= 10) {
        return PhotoValidationResult.failure(kTextBlockedMl, kTextBlockedEn);
      }

      // 2. Vehicle registration number pattern check (e.g. KL-11-AB-1234 or KL 11 or MH 02)
      final vehicleRegEx = RegExp(r'\b[A-Z]{2}[-\s]?\d{1,2}[-\s]?[A-Z]{1,3}[-\s]?\d{1,4}\b');
      if (vehicleRegEx.hasMatch(fullText.toUpperCase())) {
        return PhotoValidationResult.failure(
          'ഫോട്ടോയിലോ പശ്ചാത്തലത്തിലോ വാഹനങ്ങളോ വണ്ടി നമ്പറുകളോ പാടില്ല.',
          'Photos or backgrounds containing vehicles or license plate numbers are not permitted.',
        );
      }

      // 3. Social media handles ('@', 'insta', 'instagram', 'fb', 'snap', etc.)
      final socialKeywords = [
        '@',
        'insta',
        'instagram',
        'fb',
        'facebook',
        'snap',
        'snapchat',
        'wa.me',
        'whatsapp',
        'telegram',
        't.me',
      ];

      for (final keyword in socialKeywords) {
        if (fullText.contains(keyword)) {
          return PhotoValidationResult.failure(kTextBlockedMl, kTextBlockedEn);
        }
      }

      return PhotoValidationResult.success;
    } catch (e) {
      debugPrint('OCR Check exception: $e');
      return PhotoValidationResult.success;
    } finally {
      textRecognizer?.close();
    }
  }

  /// Verifies face clarity, single face, close-up ratio, and unobscured landmarks (eyes, nose, mouth)
  Future<PhotoValidationResult> _checkFaceClarity(
    InputImage inputImage, {
    bool isFullLength = false,
  }) async {
    FaceDetector? faceDetector;
    try {
      final options = FaceDetectorOptions(
        enableLandmarks: true,
        enableClassification: true,
        performanceMode: FaceDetectorMode.accurate,
        minFaceSize: isFullLength ? 0.03 : 0.20,
      );

      faceDetector = FaceDetector(options: options);
      final List<Face> faces = await faceDetector.processImage(inputImage);

      if (faces.isEmpty) {
        return PhotoValidationResult.failure(kFaceNotClearMl, kFaceNotClearEn);
      }

      if (faces.length > 1) {
        return PhotoValidationResult.failure(kMultipleFacesMl, kMultipleFacesEn);
      }

      final face = faces.first;

      // 1. Close-up / Half-size Ratio Check (Rejects distant/wide-angle photos where person is standing far away)
      if (!isFullLength) {
        final boundingBox = face.boundingBox;
        final imgWidth = inputImage.metadata?.size.width;
        final imgHeight = inputImage.metadata?.size.height;

        if (imgWidth != null && imgHeight != null && imgWidth > 0 && imgHeight > 0) {
          final faceAreaRatio = (boundingBox.width * boundingBox.height) / (imgWidth * imgHeight);
          if (faceAreaRatio < 0.04) {
            return PhotoValidationResult.failure(kFarAwayDistantMl, kFarAwayDistantEn);
          }
        }
      }

      // 2. Pose & Orientation Check
      final double? yaw = face.headEulerAngleY;
      final double? roll = face.headEulerAngleZ;
      final double? pitch = face.headEulerAngleX;

      if ((yaw != null && (yaw < -15.0 || yaw > 15.0)) ||
          (roll != null && (roll < -15.0 || roll > 15.0)) ||
          (pitch != null && (pitch < -15.0 || pitch > 15.0))) {
        return PhotoValidationResult.failure(
          'മുഖം ക്യാമറയിലേക്ക് നേരെ നോക്കുന്ന ചിത്രം നൽകുക. തല ചരിഞ്ഞതോ വശങ്ങളിലേക്ക് തിരിഞ്ഞതോ പാടില്ല.',
          'Please face straight towards the camera. Tilted or side-facing photos are not permitted.',
        );
      }

      // 3. Facial Feature Recognition Check (eyes, nose, mouth/lips)
      final leftEye = face.landmarks[FaceLandmarkType.leftEye];
      final rightEye = face.landmarks[FaceLandmarkType.rightEye];
      final noseBase = face.landmarks[FaceLandmarkType.noseBase];
      final bottomMouth = face.landmarks[FaceLandmarkType.bottomMouth];

      if (leftEye == null ||
          rightEye == null ||
          noseBase == null ||
          bottomMouth == null) {
        return PhotoValidationResult.failure(kFeaturesObscuredMl, kFeaturesObscuredEn);
      }

      return PhotoValidationResult.success;
    } catch (e) {
      debugPrint('Face Check exception: $e');
      return PhotoValidationResult.success;
    } finally {
      faceDetector?.close();
    }
  }
}
