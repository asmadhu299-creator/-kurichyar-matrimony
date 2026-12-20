import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/services/profile_email_lookup_helper.dart';
import '../../core/utils/flexible_profile_helper.dart';

/// Fully Automated Video Verification Screen with 3-2-1 Countdown,
/// 5-second Auto-Recording, and Auto-Upload to Cloud Storage.
class AutoVideoVerificationScreen extends StatefulWidget {
  final String userId;

  const AutoVideoVerificationScreen({super.key, required this.userId});

  static Future<void> start(
    BuildContext context, {
    required String userId,
  }) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AutoVideoVerificationScreen(userId: userId),
      ),
    );
  }

  @override
  State<AutoVideoVerificationScreen> createState() =>
      _AutoVideoVerificationScreenState();
}

class _AutoVideoVerificationScreenState
    extends State<AutoVideoVerificationScreen>
    with WidgetsBindingObserver {
  CameraController? _cameraController;
  bool _isCameraInitialized = false;

  // Countdown & Recording states
  bool _isCountingDown = true;
  int _countdownSeconds = 3;
  Timer? _countdownTimer;

  bool _isRecording = false;
  int _recordingRemainingSeconds = 5;
  double _recordingProgress = 0.0;
  Timer? _recordingTimer;

  bool _isUploading = false;
  String _statusMessage = 'ക്യാമറ ആരംഭിക്കുന്നു...';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startAutoRecordingSequence();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _recordingTimer?.cancel();
    _cameraController?.dispose();
    _cameraController = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final cameraController = _cameraController;
    if (cameraController == null || !cameraController.value.isInitialized) {
      return;
    }

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _cameraController?.dispose();
      _cameraController = null;
      setState(() {
        _isCameraInitialized = false;
      });
    } else if (state == AppLifecycleState.resumed) {
      _startAutoRecordingSequence();
    }
  }

  /// 1. Initialize front camera & launch 3-2-1 countdown
  Future<void> _startAutoRecordingSequence() async {
    if (_cameraController != null) {
      try {
        await _cameraController!.dispose();
      } catch (_) {}
      _cameraController = null;
    }

    try {
      // Request Camera and Microphone permissions
      final cameraStatus = await Permission.camera.request();
      final micStatus = await Permission.microphone.request();

      if (!cameraStatus.isGranted || !micStatus.isGranted) {
        if (mounted) {
          setState(() {
            _statusMessage = 'ക്യാമറ അനുമതി ലഭ്യമല്ല. ക്രമീകരണങ്ങളിൽ ക്യാമറ അനുമതി നൽകുക.';
          });
        }
        return;
      }

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _statusMessage = 'ക്യാമറ ലഭ്യമല്ല';
          });
        }
        return;
      }

      final frontCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      _cameraController = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: true,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.android
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );

      await _cameraController!.initialize();

      if (!mounted) return;
      setState(() {
        _isCameraInitialized = true;
        _statusMessage = 'വീഡിയോ റെക്കോർഡിംഗ് ആരംഭിക്കാൻ പോകുന്നു...';
      });

      // Start 3-2-1 Countdown
      _runCountdown();
    } catch (e) {
      debugPrint('[AUTO_VIDEO] Camera init error: $e');
      if (mounted) {
        setState(() {
          _statusMessage = 'ക്യാമറ ആരംഭിക്കുന്നതിൽ തടസ്സം നേരിട്ടു: $e';
        });
      }
    }
  }

  /// 2. Run 3-2-1 Countdown Overlay
  void _runCountdown() {
    _countdownSeconds = 3;
    _isCountingDown = true;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_countdownSeconds <= 1) {
        timer.cancel();
        setState(() {
          _isCountingDown = false;
        });
        _beginRecording();
      } else {
        setState(() {
          _countdownSeconds--;
        });
      }
    });
  }

  /// 3. Begin 5-Second Video Recording
  Future<void> _beginRecording() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }

    try {
      await _cameraController!.startVideoRecording();

      setState(() {
        _isRecording = true;
        _recordingRemainingSeconds = 5;
        _recordingProgress = 0.0;
        _statusMessage = 'തല പതുക്കെ ഇരുവശങ്ങളിലേക്കും തിരിക്കുക...';
      });

      const int totalSteps = 50; // 5 seconds * 10 steps per sec
      int currentStep = 0;

      _recordingTimer = Timer.periodic(const Duration(milliseconds: 100), (
        timer,
      ) async {
        if (!mounted) {
          timer.cancel();
          return;
        }

        currentStep++;
        setState(() {
          _recordingProgress = currentStep / totalSteps;
          _recordingRemainingSeconds = (5 - (currentStep / 10)).ceil();
        });

        if (currentStep >= totalSteps) {
          timer.cancel();
          await _stopAndUploadRecording();
        }
      });
    } catch (e) {
      debugPrint('[AUTO_VIDEO] Start recording error: $e');
      if (mounted) {
        setState(() {
          _isRecording = false;
          _statusMessage = 'റെക്കോർഡിംഗ് ആരംഭിക്കാൻ സാധിച്ചില്ല: $e';
        });
      }
    }
  }

  /// 4. Auto-Stop Recording and Upload to Cloud Storage & Profile Table
  Future<void> _stopAndUploadRecording() async {
    if (_cameraController == null || !_cameraController!.value.isRecordingVideo) {
      return;
    }

    try {
      final XFile videoFile = await _cameraController!.stopVideoRecording();

      setState(() {
        _isRecording = false;
        _isUploading = true;
        _statusMessage = 'വെരിഫിക്കേഷൻ വീഡിയോ സമർപ്പിക്കുന്നു...';
      });

      final fbUser = FirebaseAuth.instance.currentUser;
      final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(fbUser?.email);
      final userId = fbUser?.uid ??
          (widget.userId.isNotEmpty ? widget.userId : (cleanEmail.isNotEmpty ? cleanEmail : 'guest'));

      final videoUrl = await uploadLivenessVideo(videoFile.path, userId) ?? '';

      final fsPayload = {
        'video_kyc_status': 'submitted',
        'video_kyc_required': false,
        'video_kyc_url': videoUrl,
        'verification_video_url': videoUrl,
        'verification_status': 'pending_review',
        'video_kyc_submitted_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      };

      // Sync across all profile tables
      final collections = [
        'kurichiyar_profiles',
        'users',
        'profiles',
        'admin_approval_requests',
      ];
      for (final col in collections) {
        try {
          await updateFlexibleProfile(
            table: col,
            userId: userId,
            payload: fsPayload,
          );
        } catch (_) {}
      }

      await _cameraController?.dispose();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'വെരിഫിക്കേഷൻ വീഡിയോ വിജയകരമായി സമർപ്പിച്ചു!',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.green.shade800,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            margin: const EdgeInsets.all(16),
            duration: const Duration(seconds: 4),
          ),
        );
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        } else {
          Navigator.of(context).pushReplacementNamed('/auth_flow');
        }
      }
    } catch (e) {
      debugPrint('[AUTO_VIDEO] Upload error: $e');
      if (mounted) {
        setState(() {
          _isUploading = false;
          _statusMessage = 'വീഡിയോ സമർപ്പിക്കുന്നതിൽ തടസ്സം നേരിട്ടു: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isUploading && !_isRecording,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          _cameraController?.dispose();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: SafeArea(
          child: Stack(
            children: [
              SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16.0),
                  child: Column(
                    children: [
                      // Top Header Navigation Bar
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.arrow_back_ios_new,
                                color: Colors.white,
                              ),
                              onPressed: () {
                                if (!_isUploading && !_isRecording && mounted) {
                                  _cameraController?.dispose();
                                  if (Navigator.of(context).canPop()) {
                                    Navigator.of(context).pop();
                                  } else {
                                    Navigator.of(context).pushReplacementNamed('/auth_flow');
                                  }
                                }
                              },
                            ),
                            const Text(
                              'വീഡിയോ സ്ഥിരീകരണം',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 48),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Circular Camera Frame Preview
                      Center(
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 280, maxHeight: 280),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _isRecording
                                  ? Colors.redAccent
                                  : (_isCountingDown
                                        ? Colors.amberAccent
                                        : Colors.greenAccent),
                              width: 4,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (_isRecording
                                        ? Colors.redAccent
                                        : Colors.amberAccent)
                                    .withValues(alpha: 0.3),
                                blurRadius: 20,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: _isCameraInitialized && _cameraController != null
                                ? CameraPreview(_cameraController!)
                                : const Center(
                                    child: CircularProgressIndicator(
                                      color: Colors.amberAccent,
                                    ),
                                  ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Dynamic Instructions Box
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24.0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: Text(
                            _statusMessage,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _isRecording
                                  ? Colors.amberAccent
                                  : Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Linear Progress Bar During Recording
                      if (_isRecording)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 40.0),
                          child: Column(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  value: _recordingProgress,
                                  minHeight: 8,
                                  backgroundColor: Colors.white24,
                                  valueColor: const AlwaysStoppedAnimation<Color>(
                                    Colors.redAccent,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'റെക്കോർഡിംഗ് കഴിയാൻ: ${_recordingRemainingSeconds}s',
                                style: const TextStyle(
                                  color: Colors.redAccent,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),

                      if (!_isCameraInitialized && !_isUploading)
                        Padding(
                          padding: const EdgeInsets.only(top: 16.0),
                          child: ElevatedButton.icon(
                            onPressed: _startAutoRecordingSequence,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('വീണ്ടും ശ്രമിക്കുക'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.amber.shade800,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // 3-2-1 Countdown Overlay
              if (_isCameraInitialized && _isCountingDown)
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.65),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(32),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.amber.shade800.withValues(
                                alpha: 0.85,
                              ),
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.amber,
                                  blurRadius: 30,
                                  spreadRadius: 5,
                                ),
                              ],
                            ),
                            child: Text(
                              '$_countdownSeconds',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 64,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'റെക്കോർഡിംഗ് ആരംഭിക്കുന്നു...',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Uploading Spinner Overlay
              if (_isUploading)
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.8),
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(
                            color: Colors.greenAccent,
                            strokeWidth: 3,
                          ),
                          SizedBox(height: 20),
                          Text(
                            'വെരിഫിക്കേഷൻ വീഡിയോ സമർപ്പിക്കുന്നു...',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'ദയവായി കാത്തിരിക്കുക...',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
