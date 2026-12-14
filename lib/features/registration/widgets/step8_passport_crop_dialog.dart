import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../services/step8_passport_photo_helper.dart';

/// Interactive Step 8 passport face cropper (`3.5:4.5` ratio) letting users
/// freely pan/zoom onto their face and output a `<= 200 KB` passport photo.
class Step8PassportCropDialog extends StatefulWidget {
  final Uint8List sourceBytes;

  const Step8PassportCropDialog({
    super.key,
    required this.sourceBytes,
  });

  static Future<Step8CropSelection?> show(
    BuildContext context, {
    required Uint8List sourceBytes,
  }) {
    return showDialog<Step8CropSelection?>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Step8PassportCropDialog(sourceBytes: sourceBytes),
    );
  }

  @override
  State<Step8PassportCropDialog> createState() =>
      _Step8PassportCropDialogState();
}

class _Step8PassportCropDialogState extends State<Step8PassportCropDialog> {
  final TransformationController _transform = TransformationController();
  int _imgWidth = 0;
  int _imgHeight = 0;
  double _vpWidth = 245;
  double _vpHeight = 315;
  bool _initializedMatrix = false;
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    _loadDims();
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  Future<void> _loadDims() async {
    try {
      final decoded = await decodeImageFromList(widget.sourceBytes);
      final w = decoded.width;
      final h = decoded.height;
      decoded.dispose();
      if (!mounted || w <= 0 || h <= 0) return;
      setState(() {
        _imgWidth = w;
        _imgHeight = h;
        _initializedMatrix = false;
      });
    } catch (_) {
      final dims = await Step8PassportPhotoHelper.readOrientedDimensions(
        widget.sourceBytes,
      );
      if (!mounted || dims == null) return;
      setState(() {
        _imgWidth = dims.width;
        _imgHeight = dims.height;
        _initializedMatrix = false;
      });
    }
  }

  void _resetCenterMatrix(double vpW, double vpH) {
    if (_imgWidth <= 0 || _imgHeight <= 0) return;
    final coverScale = math.max(vpW / _imgWidth, vpH / _imgHeight);
    final childW = _imgWidth * coverScale;
    final childH = _imgHeight * coverScale;
    final dx = (vpW - childW) / 2;
    final dy = (vpH - childH) / 2;
    _transform.value = Matrix4.identity()..translateByDouble(dx, dy, 0.0, 1.0);
    _initializedMatrix = true;
  }

  void _zoomBy(double factor) {
    if (_applying || _imgWidth <= 0) return;
    final cur = _transform.value.clone();
    final curScale = cur.getMaxScaleOnAxis();
    final nextScale = (curScale * factor).clamp(1.0, 4.0);
    final ratio = nextScale / curScale;
    if ((ratio - 1.0).abs() < 0.01) return;
    final cx = _vpWidth / 2;
    final cy = _vpHeight / 2;
    final tx = cur.storage[12];
    final ty = cur.storage[13];
    final coverScale = math.max(_vpWidth / _imgWidth, _vpHeight / _imgHeight);
    final scaledW = _imgWidth * coverScale * nextScale;
    final scaledH = _imgHeight * coverScale * nextScale;
    final minTx = math.min(0.0, _vpWidth - scaledW);
    final minTy = math.min(0.0, _vpHeight - scaledH);
    final nextTx = (cx - ratio * (cx - tx)).clamp(minTx, 0.0);
    final nextTy = (cy - ratio * (cy - ty)).clamp(minTy, 0.0);
    _transform.value = Matrix4.identity()
      ..translateByDouble(nextTx, nextTy, 0.0, 1.0)
      ..scaleByDouble(nextScale, nextScale, 1.0, 1.0);
  }

  void _applyCrop() {
    if (_applying || _imgWidth <= 0 || _imgHeight <= 0) return;
    setState(() => _applying = true);
    final m = _transform.value;
    final rect = Step8PassportPhotoHelper.computeNormalizedCropRect(
      imageWidth: _imgWidth,
      imageHeight: _imgHeight,
      viewportWidth: _vpWidth,
      viewportHeight: _vpHeight,
      scale: m.getMaxScaleOnAxis(),
      translateX: m.storage[12],
      translateY: m.storage[13],
    );
    Navigator.of(context).pop(
      Step8CropSelection(
        sourceBytes: widget.sourceBytes,
        cropLeft: rect.left,
        cropTop: rect.top,
        cropWidth: rect.width,
        cropHeight: rect.height,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF0A1128),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.crop_rounded, color: Color(0xFFFFD700)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'ഫോട്ടോ ക്രോപ്പ് ചെയ്യുക',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70),
                  onPressed: _applying ? null : () => Navigator.of(context).pop(null),
                ),
              ],
            ),
            const Text(
              'വിരൽ ഉപയോഗിച്ച് മുഖം മാത്രം ഫ്രെയിമിൽ ക്രമീകരിച്ച് ക്രോപ്പ് ചെയ്യുക (≤ 200 KB)',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxH = math.min(constraints.maxHeight, 330.0);
                  final vpH = maxH.clamp(210.0, 330.0);
                  final vpW = math.min(
                    constraints.maxWidth,
                    vpH * Step8PassportPhotoHelper.passportAspectRatio,
                  );
                  _vpWidth = vpW;
                  _vpHeight = vpH;

                  if (_imgWidth <= 0 || _imgHeight <= 0) {
                    return SizedBox(
                      width: vpW,
                      height: vpH,
                      child: const Center(
                        child: CircularProgressIndicator(color: Color(0xFFFFD700)),
                      ),
                    );
                  }

                  if (!_initializedMatrix) {
                    _resetCenterMatrix(vpW, vpH);
                  }

                  final coverScale = math.max(vpW / _imgWidth, vpH / _imgHeight);
                  final childW = _imgWidth * coverScale;
                  final childH = _imgHeight * coverScale;

                  return Container(
                    width: vpW,
                    height: vpH,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFFFD700), width: 2),
                    ),
                    child: Stack(
                      children: [
                        InteractiveViewer(
                          transformationController: _transform,
                          constrained: false,
                          minScale: 1.0,
                          maxScale: 4.0,
                          boundaryMargin: EdgeInsets.zero,
                          child: SizedBox(
                            width: childW,
                            height: childH,
                            child: Image.memory(
                              widget.sourceBytes,
                              fit: BoxFit.fill,
                              gaplessPlayback: true,
                            ),
                          ),
                        ),
                        const IgnorePointer(
                          child: _PassportFaceGuideOverlay(),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                IconButton(
                  tooltip: 'Zoom Out',
                  onPressed: _applying ? null : () => _zoomBy(0.82),
                  icon: const Icon(Icons.zoom_out_rounded, color: Colors.white),
                ),
                TextButton.icon(
                  onPressed: _applying
                      ? null
                      : () => setState(() => _resetCenterMatrix(_vpWidth, _vpHeight)),
                  icon: const Icon(Icons.refresh_rounded, color: Color(0xFFFFD700), size: 18),
                  label: const Text('Reset', style: TextStyle(color: Colors.white)),
                ),
                IconButton(
                  tooltip: 'Zoom In',
                  onPressed: _applying ? null : () => _zoomBy(1.22),
                  icon: const Icon(Icons.zoom_in_rounded, color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _applying ? null : () => Navigator.of(context).pop(null),
                    child: const Text(
                      'റദ്ദാക്കുക',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _applying ? null : _applyCrop,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFD700),
                      foregroundColor: const Color(0xFF0A1128),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _applying
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF0A1128),
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: const Text(
                      'ക്രോപ്പ് ചെയ്യുക',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PassportFaceGuideOverlay extends StatelessWidget {
  const _PassportFaceGuideOverlay();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      painter: _PassportOverlayPainter(),
    );
  }
}

class _PassportOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final ovalPaint = Paint()
      ..color = const Color(0xFFFFD700).withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final center = Offset(size.width / 2, size.height * 0.44);
    final ovalRect = Rect.fromCenter(
      center: center,
      width: size.width * 0.62,
      height: size.height * 0.56,
    );
    canvas.drawOval(ovalRect, ovalPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
