import 'dart:io';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:video_player/video_player.dart';
import '../../core/widgets/voiceover_player.dart';

class LivenessVerificationScreen extends StatefulWidget {
  final String userId;

  const LivenessVerificationScreen({super.key, required this.userId});

  @override
  State<LivenessVerificationScreen> createState() =>
      _LivenessVerificationScreenState();
}

enum LivenessStep { lookStraight, blink, turnHead }

class _LivenessVerificationScreenState extends State<LivenessVerificationScreen>
    with WidgetsBindingObserver {
  // ML Kit: പെർഫോമൻസ് കൂട്ടാൻ ട്രാക്കിംഗും ക്ലാസിഫിക്കേഷനും മാത്രം ഓൺ ചെയ്യുന്നു
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableClassification: true,
      performanceMode: FaceDetectorMode.fast,
    ),
  );

  CameraController? _cameraController;
  VideoPlayerController? _videoPreviewController;

  bool _isProcessingImage = false;
  bool _hasFaceInFrame = false;
  bool _isStepTransitioning = false;
  bool _isLivenessPassed = false;
  bool _isRecording = false;
  bool _isPreviewingVideo = false;
  bool _isUploading = false;
  String _statusMessage = "ക്യാമറ റെഡിയാകുന്നു...";

  List<LivenessStep> _remainingSteps = [];
  LivenessStep? _currentStep;
  Timer? _fallbackTimer;
  Timer? _recordingCountdownTimer;
  int _recordingRemainingSeconds = 3;
  double _recordingProgress = 0.0;
  bool _showManualCapture = false;

  bool _lookedLeft = false;
  bool _lookedRight = false;
  DateTime _lastProcessedTime = DateTime.now();

  XFile? _recordedVideoFile;

  static final Map<DeviceOrientation, int> _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    VoiceoverPlayer.instance.init();
    _initializeLivenessSteps();
    _initializeCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fallbackTimer?.cancel();
    _recordingCountdownTimer?.cancel();
    try {
      _cameraController?.stopImageStream();
    } catch (_) {}
    _cameraController?.dispose();
    _cameraController = null;
    _videoPreviewController?.dispose();
    _videoPreviewController = null;
    _faceDetector.close();
    VoiceoverPlayer.instance.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isPreviewingVideo) return;
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      try {
        _cameraController?.stopImageStream();
      } catch (_) {}
      _cameraController?.dispose();
      _cameraController = null;
    } else if (state == AppLifecycleState.resumed) {
      _initializeCamera();
    }
  }

  void _initializeLivenessSteps() {
    _remainingSteps = [
      LivenessStep.lookStraight,
      LivenessStep.blink,
      LivenessStep.turnHead,
    ];
    _currentStep = _remainingSteps.first;
    _lookedLeft = false;
    _lookedRight = false;
    _isLivenessPassed = false;
    _hasFaceInFrame = false;
    _isPreviewingVideo = false;
    _isStepTransitioning = false;
    _recordedVideoFile = null;
  }

  void _startFallbackTimer() {
    _fallbackTimer?.cancel();
    _showManualCapture = false;
    _fallbackTimer = Timer(const Duration(seconds: 7), () {
      if (mounted && !_isLivenessPassed) {
        setState(() => _showManualCapture = true);
      }
    });
  }

  Future<void> _initializeCamera() async {
    if (_cameraController != null) {
      try {
        await _cameraController!.stopImageStream();
      } catch (_) {}
      try {
        await _cameraController!.dispose();
      } catch (_) {}
      _cameraController = null;
    }

    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() => _statusMessage = "ക്യാമറ കണ്ടെത്താനായില്ല");
        }
        return;
      }

      final frontCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      _cameraController = CameraController(
        frontCamera,
        ResolutionPreset.low, // ഫോൺ ചൂടാവാതിരിക്കാൻ Low/Medium റെസലൂഷൻ
        enableAudio: false,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.android
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );

      await _cameraController!.initialize();
      if (mounted) {
        setState(() => _statusMessage = _getStepInstruction(_currentStep!));
        await _cameraController!.startImageStream(_processCameraImage);
        _speakStepPrompt(_currentStep!);
        _startFallbackTimer();
      }
    } catch (e) {
      debugPrint("Camera initialize error: $e");
      if (mounted) {
        setState(() => _statusMessage = "ക്യാമറ ആരംഭിക്കുന്നതിൽ തടസ്സം: $e");
      }
    }
  }

  void _speakStepPrompt(LivenessStep step) {
    String text = "";
    switch (step) {
      case LivenessStep.lookStraight:
        text = "നേരെ നോക്കുക";
        break;
      case LivenessStep.blink:
        text = "കണ്ണുകൾ ചിമ്മുക";
        break;
      case LivenessStep.turnHead:
        text = "തല തിരിക്കുക";
        break;
    }
    VoiceoverPlayer.instance.speak(text);
  }

  String _getStepInstruction(LivenessStep step) {
    switch (step) {
      case LivenessStep.lookStraight:
        return "നേരെ നോക്കുക\n(Look Straight at camera)";
      case LivenessStep.blink:
        return "കണ്ണുകൾ ചിമ്മുക\n(Blink your eyes)";
      case LivenessStep.turnHead:
        return "തല തിരിക്കുക\n(Turn head slightly)";
    }
  }

  Future<void> _processCameraImage(CameraImage image) async {
    // ഫോണിന് ഭാരം കുറയ്ക്കാൻ ഓരോ 350 മില്ലിസെക്കൻഡിലും ഒരു ഫ്രെയിം മാത്രം എടുക്കുന്നു
    final now = DateTime.now();
    if (now.difference(_lastProcessedTime).inMilliseconds < 350) return;
    if (_isProcessingImage ||
        _isLivenessPassed ||
        _cameraController == null ||
        _isPreviewingVideo ||
        _isStepTransitioning) {
      return;
    }

    _isProcessingImage = true;
    _lastProcessedTime = now;

    try {
      final camera = _cameraController!.description;
      final sensorOrientation = camera.sensorOrientation;

      InputImageRotation? rotation;
      if (defaultTargetPlatform == TargetPlatform.android) {
        var rotationCompensation =
            _orientations[_cameraController!.value.deviceOrientation];
        if (rotationCompensation != null) {
          if (camera.lensDirection == CameraLensDirection.front) {
            rotationCompensation =
                (sensorOrientation + rotationCompensation) % 360;
          } else {
            rotationCompensation =
                (sensorOrientation - rotationCompensation + 360) % 360;
          }
          rotation = InputImageRotationValue.fromRawValue(rotationCompensation);
        }
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        rotation = InputImageRotationValue.fromRawValue(sensorOrientation);
      }
      rotation ??= InputImageRotationValue.fromRawValue(sensorOrientation) ??
          InputImageRotation.rotation270deg;

      final inputImageFormat =
          InputImageFormatValue.fromRawValue(image.format.raw) ??
          InputImageFormat.nv21;

      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();

      final inputImage = InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: inputImageFormat,
          bytesPerRow: image.planes[0].bytesPerRow,
        ),
      );

      final faces = await _faceDetector.processImage(inputImage);

      if (faces.isEmpty) {
        if (_hasFaceInFrame && mounted) {
          setState(() => _hasFaceInFrame = false);
        }
        _setStatusMessage("മുഖം വൃത്തത്തിന് നടുവിലാക്കുക...");
      } else {
        if (!_hasFaceInFrame && mounted) {
          setState(() => _hasFaceInFrame = true);
        }
        _evaluateLiveness(faces.first);
      }
    } catch (e) {
      debugPrint("ML Kit processing error: $e");
    } finally {
      _isProcessingImage = false;
    }
  }

  void _setStatusMessage(String msg) {
    if (mounted && _statusMessage != msg) {
      setState(() => _statusMessage = msg);
    }
  }

  Future<void> _evaluateLiveness(Face face) async {
    if (_currentStep == null || _isStepTransitioning) return;
    bool passed = false;

    switch (_currentStep!) {
      case LivenessStep.lookStraight:
        if (face.headEulerAngleY != null && face.headEulerAngleX != null) {
          if (face.headEulerAngleY!.abs() <= 12 &&
              face.headEulerAngleX!.abs() <= 12) {
            passed = true;
          }
        } else {
          passed = true;
        }
        break;

      case LivenessStep.blink:
        if (face.leftEyeOpenProbability != null &&
            face.rightEyeOpenProbability != null) {
          final left = face.leftEyeOpenProbability!;
          final right = face.rightEyeOpenProbability!;
          if (left < 0.35 || right < 0.35) {
            passed = true;
          }
        }
        break;

      case LivenessStep.turnHead:
        if (face.headEulerAngleY != null) {
          if (face.headEulerAngleY! > 12) _lookedLeft = true;
          if (face.headEulerAngleY! < -12) _lookedRight = true;
          if (_lookedLeft || _lookedRight) {
            passed = true;
          }
        }
        break;
    }

    if (passed) {
      _isStepTransitioning = true;
      HapticFeedback.lightImpact();

      if (mounted) {
        setState(() => _statusMessage = "✅ ഘട്ടം വിജയകരം!");
      }

      await Future.delayed(const Duration(milliseconds: 600));

      if (_remainingSteps.isNotEmpty) {
        _remainingSteps.removeAt(0);
      }

      if (_remainingSteps.isEmpty) {
        _fallbackTimer?.cancel();
        _completeLivenessTracking();
      } else {
        if (mounted) {
          setState(() {
            _currentStep = _remainingSteps.first;
            _showManualCapture = false;
            _isStepTransitioning = false;
          });
          _speakStepPrompt(_currentStep!);
          _setStatusMessage("അടുത്തത്:\n${_getStepInstruction(_currentStep!)}");
          _startFallbackTimer();
        }
      }
    }
  }

  Future<void> _completeLivenessTracking() async {
    if (!mounted) return;
    setState(() {
      _isLivenessPassed = true;
      _statusMessage = "ലൈവ്‌നെസ്സ് പൂർത്തിയായി! 3 സെക്കൻഡ് വീഡിയോ എടുക്കുന്നു...";
    });

    try {
      await _cameraController?.stopImageStream();
    } catch (_) {}

    await Future.delayed(const Duration(milliseconds: 300));
    await _startVideoRecordingSequence();
  }

  /// കൃത്യം 3 സെക്കൻഡ് മാത്രം വീഡിയോ റെക്കോർഡ് ചെയ്യുന്നു
  Future<void> _startVideoRecordingSequence() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }

    try {
      if (_cameraController!.value.isRecordingVideo) {
        await _cameraController!.stopVideoRecording();
      }

      await _cameraController!.startVideoRecording();
      setState(() {
        _isRecording = true;
        _recordingRemainingSeconds = 3;
        _recordingProgress = 0.0;
      });

      const int totalSteps = 30; // 3 സെക്കൻഡിനായി 30 സ്റ്റെപ്പുകൾ (100ms വീതം)
      int currentStep = 0;

      _recordingCountdownTimer?.cancel();
      _recordingCountdownTimer = Timer.periodic(
        const Duration(milliseconds: 100),
        (timer) async {
          if (!mounted) {
            timer.cancel();
            return;
          }

          currentStep++;
          setState(() {
            _recordingProgress = currentStep / totalSteps;
            _recordingRemainingSeconds = (3 - (currentStep / 10)).ceil();
          });

          if (currentStep >= totalSteps) {
            timer.cancel();
            try {
              final XFile file = await _cameraController!.stopVideoRecording();
              if (mounted) {
                setState(() {
                  _isRecording = false;
                  _recordedVideoFile = file;
                });
                await _initVideoPreview(file);
              }
            } catch (recErr) {
              debugPrint("Error stopping video recording: $recErr");
              if (mounted) setState(() => _isRecording = false);
            }
          }
        },
      );
    } catch (e) {
      debugPrint("Error recording video: $e");
      _setStatusMessage("വീഡിയോ റെക്കോർഡിംഗിൽ തടസ്സം: $e");
      if (mounted) setState(() => _isRecording = false);
    }
  }

  Future<void> _initVideoPreview(XFile file) async {
    try {
      _videoPreviewController?.dispose();
      _videoPreviewController = VideoPlayerController.file(File(file.path));
      await _videoPreviewController!.initialize();
      await _videoPreviewController!.setLooping(true);
      await _videoPreviewController!.play();

      if (mounted) {
        setState(() {
          _isPreviewingVideo = true;
          _statusMessage = "വീഡിയോ പരിശോധിച്ച് സമർപ്പിക്കുക";
        });
      }
    } catch (e) {
      debugPrint("Error initializing video preview: $e");
    }
  }

  Future<void> _retakeVideo() async {
    await _videoPreviewController?.pause();
    await _videoPreviewController?.dispose();
    _videoPreviewController = null;

    setState(() {
      _isPreviewingVideo = false;
      _isLivenessPassed = false;
      _recordedVideoFile = null;
      _statusMessage = "വീണ്ടും ആരംഭിക്കുന്നു...";
    });

    _initializeLivenessSteps();
    await _initializeCamera();
  }

  Future<String?> _uploadToFirebaseStorage(String filePath, String userId) async {
    try {
      final file = File(filePath);
      final fileExt = filePath.split('.').last;
      final fileName = '${userId}_${DateTime.now().millisecondsSinceEpoch}.$fileExt';
      final storageRef =
          FirebaseStorage.instance.ref().child('liveness_videos/$userId/$fileName');

      final uploadTask = await storageRef.putFile(
        file,
        SettableMetadata(contentType: 'video/$fileExt'),
      );
      return await uploadTask.ref.getDownloadURL();
    } catch (e) {
      debugPrint("Firebase Storage upload error: $e");
      return null;
    }
  }

  Future<void> _submitVideoVerification() async {
    if (_recordedVideoFile == null) return;

    setState(() => _isUploading = true);

    try {
      final filePath = _recordedVideoFile!.path;
      final String? firebaseUrl =
          await _uploadToFirebaseStorage(filePath, widget.userId);

      final String finalVideoUrl = firebaseUrl ?? '';

      // Cloud Firestore update
      try {
        final Map<String, dynamic> firestoreData = {
          'verification_video_url': finalVideoUrl,
          'liveness_video_url': finalVideoUrl,
          'verification_status': 'pending_review',
          'video_verification_status': 'pending',
          'liveness_status': 'SUBMITTED',
          'is_liveness_verified': false,
          'liveness_submitted_at': FieldValue.serverTimestamp(),
          'updated_at': FieldValue.serverTimestamp(),
        };
        if (firebaseUrl != null) {
          firestoreData['firebase_liveness_video_url'] = firebaseUrl;
        }

        await FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .doc(widget.userId)
            .set(firestoreData, SetOptions(merge: true));

        await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.userId)
            .set(firestoreData, SetOptions(merge: true));
      } catch (fsErr) {
        debugPrint("Firestore sync error: $fsErr");
      }

      _videoPreviewController?.dispose();
      await _cameraController?.dispose();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('വീഡിയോ വിജയകരമായി സമർപ്പിച്ചു!'),
            backgroundColor: Colors.green.shade800,
          ),
        );

        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        } else {
          Navigator.of(context).pushReplacementNamed('/auth_flow');
        }
      }
    } catch (e) {
      debugPrint("Upload error: $e");
      if (mounted) {
        setState(() {
          _isUploading = false;
          _statusMessage = "സമർപ്പിക്കുന്നതിൽ തടസ്സം: $e";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color borderColor = _isLivenessPassed
        ? Colors.greenAccent
        : (_hasFaceInFrame ? Colors.amberAccent : Colors.redAccent);

    return PopScope(
      canPop: !_isUploading && !_isRecording,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          _cameraController?.dispose();
          _videoPreviewController?.dispose();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                      onPressed: () {
                        if (!_isUploading && !_isRecording && mounted) {
                          _cameraController?.dispose();
                          _videoPreviewController?.dispose();
                          Navigator.of(context).maybePop();
                        }
                      },
                    ),
                    const Text(
                      'വീഡിയോ ലൈവ്‌നെസ്സ്',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),

              const Spacer(),

              Center(
                child: Container(
                  width: 270,
                  height: 270,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: borderColor, width: 4),
                  ),
                  child: ClipOval(
                    child: _isPreviewingVideo &&
                            _videoPreviewController != null &&
                            _videoPreviewController!.value.isInitialized
                        ? AspectRatio(
                            aspectRatio: _videoPreviewController!.value.aspectRatio,
                            child: VideoPlayer(_videoPreviewController!),
                          )
                        : (_cameraController != null &&
                                _cameraController!.value.isInitialized
                            ? Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.rotationY(math.pi),
                                child: CameraPreview(_cameraController!),
                              )
                            : const Center(
                                child: CircularProgressIndicator(color: Colors.amber),
                              )),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Text(
                  _statusMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _isLivenessPassed
                        ? Colors.greenAccent
                        : (_hasFaceInFrame ? Colors.white : Colors.redAccent),
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              const SizedBox(height: 16),

              if (_isRecording)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40.0),
                  child: Column(
                    children: [
                      LinearProgressIndicator(
                        value: _recordingProgress,
                        color: Colors.redAccent,
                        backgroundColor: Colors.white24,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'റെക്കോർഡിംഗ്: ${_recordingRemainingSeconds}s',
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ],
                  ),
                ),

              if (_showManualCapture && !_isLivenessPassed && !_isPreviewingVideo)
                TextButton(
                  onPressed: () {
                    _fallbackTimer?.cancel();
                    setState(() {
                      _showManualCapture = false;
                      if (_remainingSteps.isNotEmpty) _remainingSteps.removeAt(0);
                      if (_remainingSteps.isEmpty) {
                        _completeLivenessTracking();
                      } else {
                        _currentStep = _remainingSteps.first;
                        _speakStepPrompt(_currentStep!);
                        _statusMessage = _getStepInstruction(_currentStep!);
                        _startFallbackTimer();
                      }
                    });
                  },
                  child: const Text('സ്കിപ്പ് ചെയ്യുക (Skip)', style: TextStyle(color: Colors.orange)),
                ),

              const Spacer(),

              if (_isPreviewingVideo && !_isUploading)
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _retakeVideo,
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.amberAccent),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: const Text('വീണ്ടും എടുക്കുക', style: TextStyle(color: Colors.amberAccent)),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _submitVideoVerification,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: const Text('സമർപ്പിക്കുക', style: TextStyle(color: Colors.white)),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
