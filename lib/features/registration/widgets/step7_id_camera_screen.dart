import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../../../core/services/id_auto_capture_detector.dart';
import '../services/id_camera_crop_helper.dart';
import 'id_camera_frame_overlay.dart';

/// Zero-tap auto-capture ID camera with 1.586:1 corner alignment and dark-room auto flash.
class Step7IdCameraScreen extends StatefulWidget {
  const Step7IdCameraScreen({super.key});

  @override
  State<Step7IdCameraScreen> createState() => _Step7IdCameraScreenState();
}

class _Step7IdCameraScreenState extends State<Step7IdCameraScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _initialized = false;
  bool _initializing = false;
  bool _disposed = false;
  bool _didPopResult = false;
  bool _capturing = false;
  bool _lowLight = false;
  bool _flashOn = false;
  bool _cardDetected = false;
  bool _userOverrodeFlash = false;
  String? _errorMessage;
  int _darkStreak = 0;
  int _brightStreak = 0;
  int _steadySharpFrames = 0;
  Uint8List? _previousRoiSignature;
  DateTime _lastFrameSample = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _disposeCamera();
    super.dispose();
  }

  void _popOnce(dynamic result) {
    if (!mounted || _didPopResult) return;
    _didPopResult = true;
    Navigator.of(context).pop(result);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_disposed || _didPopResult) return;
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      if (_capturing || _initializing) return;
      _disposeCamera();
      if (mounted) {
        setState(() => _initialized = false);
      }
    } else if (state == AppLifecycleState.resumed &&
        !_capturing &&
        !_initializing &&
        _controller == null) {
      _initCamera();
    }
  }

  Future<void> _disposeCamera() async {
    final c = _controller;
    _controller = null;
    if (c == null) return;
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    try {
      await c.setFlashMode(FlashMode.off);
    } catch (_) {}
    try {
      await c.dispose();
    } catch (_) {}
  }

  Future<void> _initCamera() async {
    if (_initializing || _disposed || _didPopResult) return;
    _initializing = true;
    try {
      final cameras = await availableCameras();
      if (_disposed || _didPopResult) return;
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() => _errorMessage = 'ക്യാമറ കണ്ടെത്താൻ കഴിഞ്ഞില്ല.');
        }
        return;
      }
      final backCam = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        backCam,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize();
      if (_disposed || _didPopResult) {
        await controller.dispose();
        return;
      }
      _controller = controller;
      await _safeSetFlash(controller, FlashMode.auto);
      try {
        await controller.setFocusMode(FocusMode.auto);
      } catch (_) {}
      try {
        await controller.startImageStream(_onPreviewFrame);
      } catch (_) {}
      if (mounted) {
        setState(() {
          _initialized = true;
          _errorMessage = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'ക്യാമറ തുറക്കാൻ അനുമതി ആവശ്യമാണ്.');
      }
    } finally {
      _initializing = false;
    }
  }

  void _onPreviewFrame(CameraImage image) {
    if (!mounted || _capturing || image.planes.isEmpty) return;
    final now = DateTime.now();
    if (now.difference(_lastFrameSample).inMilliseconds < 300) return;
    _lastFrameSample = now;

    final plane = image.planes.first;
    final eval = IdAutoCaptureDetector.evaluatePreviewPlane(
      planeBytes: plane.bytes,
      width: image.width,
      height: image.height,
      bytesPerRow: plane.bytesPerRow,
      bytesPerPixel: plane.bytesPerPixel ?? 1,
      previousSignature: _previousRoiSignature,
    );
    _previousRoiSignature = eval.roiSignature;

    if (eval.isLowLight) {
      _darkStreak++;
      _brightStreak = 0;
    } else if (eval.meanLuma > 120.0) {
      _brightStreak++;
      _darkStreak = 0;
    }

    if (!_userOverrodeFlash && _darkStreak >= 2 && !_flashOn) {
      _enableDarkRoomFlash();
    } else if (!_userOverrodeFlash && _brightStreak >= 2 && _flashOn) {
      _restoreAutoFlash();
    }

    if (eval.readyForAutoCapture) {
      _steadySharpFrames++;
      if (!_cardDetected && mounted) {
        setState(() => _cardDetected = true);
      }
      if (_steadySharpFrames >= 2) {
        _capture();
      }
    } else if (eval.hasCardSignal) {
      if (!_cardDetected && mounted) {
        setState(() => _cardDetected = true);
      }
      if (_steadySharpFrames > 1) _steadySharpFrames = 1;
    } else {
      _steadySharpFrames = 0;
      if (_cardDetected && mounted) {
        setState(() => _cardDetected = false);
      }
    }
  }

  Future<void> _enableDarkRoomFlash() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final ok = await _safeSetFlash(c, FlashMode.torch) ||
        await _safeSetFlash(c, FlashMode.always);
    if (mounted) {
      setState(() {
        _lowLight = true;
        _flashOn = ok;
      });
    }
  }

  Future<void> _restoreAutoFlash() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    await _safeSetFlash(c, FlashMode.auto);
    if (mounted) {
      setState(() {
        _lowLight = false;
        _flashOn = false;
      });
    }
  }

  Future<bool> _safeSetFlash(CameraController c, FlashMode mode) async {
    try {
      await c.setFlashMode(mode);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _toggleManualFlash() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _capturing) return;
    _userOverrodeFlash = true;
    final nextOn = !_flashOn;
    final applied = nextOn
        ? (await _safeSetFlash(c, FlashMode.torch) ||
            await _safeSetFlash(c, FlashMode.always))
        : await _safeSetFlash(c, FlashMode.off);
    if (mounted) {
      setState(() => _flashOn = nextOn && applied);
    }
  }

  Future<void> _capture() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _capturing) return;
    setState(() => _capturing = true);
    try {
      if (c.value.isStreamingImages) {
        try {
          await c.stopImageStream();
        } catch (_) {}
      }
      if (_lowLight && !_flashOn && !_userOverrodeFlash) {
        await _safeSetFlash(c, FlashMode.always);
      }
      final raw = await c.takePicture();
      await _safeSetFlash(c, FlashMode.off);
      final framedPath = await IdCameraCropHelper.cropToCardFrame(raw.path);
      _popOnce(XFile(framedPath));
    } catch (_) {
      if (mounted) {
        setState(() {
          _capturing = false;
          _steadySharpFrames = 0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_capturing,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: const Text(
            'തിരിച്ചറിയൽ കാർഡ് സ്കാനർ',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          actions: [
            IconButton(
              icon: Icon(_flashOn ? Icons.flash_on : Icons.flash_auto),
              tooltip: 'Flash',
              onPressed: _toggleManualFlash,
            ),
          ],
        ),
        body: _errorMessage != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => _popOnce(false),
                        child: const Text('സിസ്റ്റം ക്യാമറ ഉപയോഗിക്കുക'),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () => _popOnce(null),
                        child: const Text(
                          'തിരികെ പോകുക',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : (!_initialized || _controller == null)
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFFFFD700)),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Center(child: CameraPreview(_controller!)),
                      IdCameraFrameOverlay(
                        isLowLight: _lowLight,
                        isFlashOn: _flashOn,
                        cardDetected: _cardDetected,
                        autoCapturing: _capturing,
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 24,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black87,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _capturing
                                        ? Icons.hourglass_top_rounded
                                        : Icons.center_focus_strong_rounded,
                                    color: const Color(0xFFFFD700),
                                    size: 16,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      _capturing
                                          ? 'AI പ്രോസസ്സിംഗ്...'
                                          : 'ബട്ടൺ അമർത്തേണ്ടതില്ല — കാർഡ് കാണിച്ചാൽ സ്വയം എടുക്കും',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: _capturing ? null : _capture,
                              icon: const Icon(
                                Icons.camera_alt_outlined,
                                color: Colors.white70,
                                size: 16,
                              ),
                              label: const Text(
                                'ഉടൻ എടുക്കാൻ ഇവിടെ തൊടാം (ഐച്ഛികം)',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
