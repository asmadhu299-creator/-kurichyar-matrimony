import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';

class ImageEditingScreen extends StatefulWidget {
  final String? imagePath;
  final File? imageFile;
  final Function(File editedFile)? onSave;
  final Function(File editedFile)? onSend;

  const ImageEditingScreen({
    super.key,
    this.imagePath,
    this.imageFile,
    this.onSave,
    this.onSend,
  }) : assert(imagePath != null || imageFile != null, 'Either imagePath or imageFile must be provided');

  @override
  State<ImageEditingScreen> createState() => _ImageEditingScreenState();
}

class _ImageEditingScreenState extends State<ImageEditingScreen> {
  final GlobalKey _previewKey = GlobalKey();

  String _selectedTool = '3D എഫക്റ്റ്';
  bool _isSaving = false;

  // 1. 3D Effect State
  double _tiltX = 0.0;
  double _tiltY = 0.0;
  double _elevation = 0.0;

  // 2. Filters State
  String _activeFilter = 'Original';

  // 3. Lighting State
  double _brightness = 0.0; // -0.5 to 0.5
  double _contrast = 1.0;   // 0.5 to 1.5

  // 4. Blur State
  double _blurSigma = 0.0; // 0.0 to 10.0

  // 5. Crop / Aspect Ratio State
  double? _aspectRatio; // null = free, 1.0 = square, 4/5 = portrait, 16/9 = landscape

  // 6. Text Overlay State
  String _overlayText = '';
  Color _textColor = Colors.white;
  Offset _textPosition = const Offset(100, 150);

  // 7. AI Enhance State
  bool _aiEnhanceEnabled = false;

  // 8. Frames State
  String _activeFrame = 'None';

  // 9. Overlay State
  String _activeOverlay = 'None';

  // 10. Brush / Doodle State
  final List<List<Offset>> _brushStrokes = [];
  final List<Color> _strokeColors = [];
  Color _brushColor = Colors.amber;

  // 10 പ്രധാന എഡിറ്റിംഗ് ടൂളുകളുടെ ലിസ്റ്റ്
  final List<Map<String, dynamic>> _editingTools = [
    {'name': '3D എഫക്റ്റ്', 'icon': Icons.layers_rounded},
    {'name': 'ഫിൽട്ടറുകൾ', 'icon': Icons.filter_vintage_rounded},
    {'name': 'ലൈറ്റിംഗ്', 'icon': Icons.brightness_6_rounded},
    {'name': 'ബ്ലർ', 'icon': Icons.blur_on_rounded},
    {'name': 'ക്രോപ്പ്', 'icon': Icons.crop_rounded},
    {'name': 'ടെക്സ്റ്റ്', 'icon': Icons.text_fields_rounded},
    {'name': 'AI എൻഹാൻസ്', 'icon': Icons.auto_fix_high_rounded},
    {'name': 'ഫ്രെയിംസ്', 'icon': Icons.border_outer_rounded},
    {'name': 'ഓവർലേ', 'icon': Icons.flare_rounded},
    {'name': 'ബ്രഷ്', 'icon': Icons.brush_rounded},
  ];

  // എഡിറ്റ് ചെയ്ത ഫോട്ടോ ക്യാപ്ചർ ചെയ്ത് ഫയലായി സേവ് ചെയ്യുന്നു
  Future<void> _saveAndReturnImage() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    try {
      final boundary =
          _previewKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw Exception('Preview not found');

      final ui.Image image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData?.buffer.asUint8List();

      if (pngBytes != null) {
        final tempDir = await getTemporaryDirectory();
        final editedFile = File(
          '${tempDir.path}/edited_${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
        await editedFile.writeAsBytes(pngBytes);

        if (mounted) {
          (widget.onSend ?? widget.onSave)?.call(editedFile);
          Navigator.pop(context, editedFile);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ഫോട്ടോ സേവ് ചെയ്യുന്നതിൽ പരാജയപ്പെട്ടു: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ഫിൽട്ടർ മാട്രിക്സുകൾ
  ColorFilter _getColorFilter() {
    if (_aiEnhanceEnabled) {
      // AI Smart auto-vibrance & clarity matrix
      return const ColorFilter.matrix(<double>[
        1.15, 0, 0, 0, 8,
        0, 1.15, 0, 0, 8,
        0, 0, 1.15, 0, 8,
        0, 0, 0, 1, 0,
      ]);
    }

    if (_brightness != 0.0 || _contrast != 1.0) {
      final b = _brightness * 255;
      final c = _contrast;
      final t = (1.0 - c) / 2.0 * 255;
      return ColorFilter.matrix(<double>[
        c, 0, 0, 0, b + t,
        0, c, 0, 0, b + t,
        0, 0, c, 0, b + t,
        0, 0, 0, 1, 0,
      ]);
    }

    switch (_activeFilter) {
      case 'Sepia':
        return const ColorFilter.matrix(<double>[
          0.393, 0.769, 0.189, 0, 0,
          0.349, 0.686, 0.168, 0, 0,
          0.272, 0.534, 0.131, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      case 'B&W':
        return const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      case 'Vintage':
        return const ColorFilter.matrix(<double>[
          0.9, 0.5, 0.1, 0, 0,
          0.3, 0.8, 0.1, 0, 0,
          0.2, 0.3, 0.5, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      case 'Warm':
        return const ColorFilter.matrix(<double>[
          1.1, 0, 0, 0, 15,
          0, 1.0, 0, 0, 5,
          0, 0, 0.9, 0, -10,
          0, 0, 0, 1, 0,
        ]);
      case 'Cool':
        return const ColorFilter.matrix(<double>[
          0.9, 0, 0, 0, -10,
          0, 1.0, 0, 0, 5,
          0, 0, 1.15, 0, 15,
          0, 0, 0, 1, 0,
        ]);
      default:
        return const ColorFilter.mode(Colors.transparent, BlendMode.dst);
    }
  }

  // ഫ്രെയിം ബോർഡർ അലങ്കാരം
  BoxDecoration _getFrameDecoration() {
    switch (_activeFrame) {
      case 'Gold':
        return BoxDecoration(
          border: Border.all(color: const Color(0xFFFFD700), width: 8),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: Colors.amber.withValues(alpha: 0.6), blurRadius: 15),
          ],
        );
      case 'Kerala':
        return BoxDecoration(
          border: Border.all(color: const Color(0xFF8B0000), width: 6),
          borderRadius: BorderRadius.circular(12),
          gradient: const LinearGradient(
            colors: [Color(0xFFD4AF37), Color(0xFF8B0000)],
          ),
        );
      case 'Minimal':
        return BoxDecoration(
          border: Border.all(color: Colors.white, width: 8),
          borderRadius: BorderRadius.circular(8),
        );
      default:
        return BoxDecoration(borderRadius: BorderRadius.circular(12));
    }
  }

  @override
  Widget build(BuildContext context) {
    final imageFile = widget.imageFile ?? File(widget.imagePath!);

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: const Text('ഫോട്ടോ എഡിറ്റിംഗ് (Photo Editor)'),
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
        actions: [
          if (_isSaving)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.send, size: 26),
              tooltip: 'ചാറ്റിലേക്ക് അയക്കുക (Send)',
              onPressed: _saveAndReturnImage,
            ),
        ],
      ),
      body: Column(
        children: [
          // 1. ഫോട്ടോ കാണിക്കുന്ന പ്രിവ്യൂ ഏരിയ
          Expanded(
            child: Center(
              child: GestureDetector(
                onPanUpdate: _selectedTool == '3D എഫക്റ്റ്'
                    ? (details) {
                        setState(() {
                          _tiltY += details.delta.dx * 0.005;
                          _tiltX -= details.delta.dy * 0.005;
                          _tiltX = _tiltX.clamp(-0.4, 0.4);
                          _tiltY = _tiltY.clamp(-0.4, 0.4);
                        });
                      }
                    : null,
                child: RepaintBoundary(
                  key: _previewKey,
                  child: Transform(
                    alignment: FractionalOffset.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.001) // perspective
                      ..rotateX(_tiltX)
                      ..rotateY(_tiltY),
                    child: Container(
                      margin: const EdgeInsets.all(16),
                      decoration: _getFrameDecoration().copyWith(
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.6),
                            blurRadius: 20 + _elevation * 10,
                            offset: Offset(_tiltY * 30, _tiltX * 30 + 10),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _aspectRatio != null
                          ? AspectRatio(
                              aspectRatio: _aspectRatio!,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  // Base Photo with Filter & Blur
                                  ColorFiltered(
                                    colorFilter: _getColorFilter(),
                                    child: ImageFiltered(
                                      imageFilter: ui.ImageFilter.blur(
                                        sigmaX: _blurSigma,
                                        sigmaY: _blurSigma,
                                      ),
                                      child: imageFile.existsSync()
                                          ? Image.file(imageFile, fit: BoxFit.cover)
                                          : const Center(
                                              child: Text(
                                                'ചിത്രം ലഭ്യമല്ല',
                                                style: TextStyle(color: Colors.white70),
                                              ),
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Container(
                              constraints: BoxConstraints(
                                maxHeight: MediaQuery.of(context).size.height * 0.55,
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  ColorFiltered(
                                    colorFilter: _getColorFilter(),
                                    child: ImageFiltered(
                                      imageFilter: ui.ImageFilter.blur(
                                        sigmaX: _blurSigma,
                                        sigmaY: _blurSigma,
                                      ),
                                      child: imageFile.existsSync()
                                          ? Image.file(
                                              imageFile,
                                              fit: BoxFit.contain, // ഫോട്ടോ കട്ടാകാതെ മുഴുവനായി കാണിക്കാൻ
                                            )
                                          : const Center(
                                              child: Text(
                                                'ചിത്രം ലഭ്യമല്ല',
                                                style: TextStyle(color: Colors.white70),
                                              ),
                                            ),
                                    ),
                                  ),

                            // Overlay Filter (Light leak, Vignette)
                            if (_activeOverlay == 'Vignette')
                              Container(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.7),
                                    ],
                                    radius: 0.85,
                                  ),
                                ),
                              )
                            else if (_activeOverlay == 'Light Leak')
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Colors.orangeAccent.withValues(alpha: 0.4),
                                      Colors.transparent,
                                      Colors.purpleAccent.withValues(alpha: 0.3),
                                    ],
                                  ),
                                ),
                              ),

                            // Brush Doodles
                            CustomPaint(
                              painter: _BrushPainter(
                                strokes: _brushStrokes,
                                colors: _strokeColors,
                              ),
                            ),

                            // Brush Gesture Detector
                            if (_selectedTool == 'ബ്രഷ്')
                              GestureDetector(
                                onPanStart: (details) {
                                  setState(() {
                                    _brushStrokes.add([details.localPosition]);
                                    _strokeColors.add(_brushColor);
                                  });
                                },
                                onPanUpdate: (details) {
                                  setState(() {
                                    if (_brushStrokes.isNotEmpty) {
                                      _brushStrokes.last.add(details.localPosition);
                                    }
                                  });
                                },
                              ),

                            // Draggable Text Overlay
                            if (_overlayText.isNotEmpty)
                              Positioned(
                                left: _textPosition.dx,
                                top: _textPosition.dy,
                                child: GestureDetector(
                                  onPanUpdate: (details) {
                                    setState(() {
                                      _textPosition += details.delta;
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.55),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      _overlayText,
                                      style: TextStyle(
                                        color: _textColor,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 2. സജീവ ടൂളിന്റെ ഓപ്ഷനുകൾ (Tool Controls Bar)
          _buildToolOptionsBar(),

          // 3. താഴെയുള്ള 10 എഡിറ്റിംഗ് ടൂളുകളുടെ ലിസ്റ്റ് (Horizontal Scrollable Bar)
          Container(
            height: 90,
            color: const Color(0xFF1E1E1E),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _editingTools.length,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              itemBuilder: (context, index) {
                final tool = _editingTools[index];
                final isSelected = _selectedTool == tool['name'];

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedTool = tool['name'];
                    });
                  },
                  child: Container(
                    width: 75,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF000080).withValues(alpha: 0.3)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected ? Colors.amber : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          tool['icon'],
                          color: isSelected ? Colors.amber : Colors.white70,
                          size: 24,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tool['name'],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            color: isSelected ? Colors.amber : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // സജീവ ടൂളിന്റെ കൺട്രോൾ പാനൽ
  Widget _buildToolOptionsBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: const Color(0xFF282828),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: _getToolControls(),
      ),
    );
  }

  Widget _getToolControls() {
    switch (_selectedTool) {
      case '3D എഫക്റ്റ്':
        return Row(
          children: [
            const Text('3D ടിൽറ്റ്:', style: TextStyle(color: Colors.white, fontSize: 12)),
            Expanded(
              child: Slider(
                value: _elevation,
                min: 0.0,
                max: 2.0,
                activeColor: Colors.amber,
                onChanged: (v) => setState(() => _elevation = v),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.white70),
              tooltip: 'റീസെറ്റ്',
              onPressed: () => setState(() {
                _tiltX = 0.0;
                _tiltY = 0.0;
                _elevation = 0.0;
              }),
            ),
          ],
        );

      case 'ഫിൽട്ടറുകൾ':
        final filters = ['Original', 'Sepia', 'B&W', 'Vintage', 'Warm', 'Cool'];
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: filters.map((f) {
              final active = _activeFilter == f;
              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: ChoiceChip(
                  label: Text(f),
                  selected: active,
                  selectedColor: Colors.amber,
                  labelStyle: TextStyle(
                    color: active ? Colors.black : Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  backgroundColor: const Color(0xFF3A3A3A),
                  onSelected: (_) => setState(() => _activeFilter = f),
                ),
              );
            }).toList(),
          ),
        );

      case 'ലൈറ്റിംഗ്':
        return Row(
          children: [
            const Icon(Icons.wb_sunny, color: Colors.amber, size: 18),
            Expanded(
              child: Slider(
                value: _brightness,
                min: -0.3,
                max: 0.3,
                activeColor: Colors.amber,
                onChanged: (v) => setState(() => _brightness = v),
              ),
            ),
            const Icon(Icons.contrast, color: Colors.white70, size: 18),
            Expanded(
              child: Slider(
                value: _contrast,
                min: 0.7,
                max: 1.4,
                activeColor: Colors.white,
                onChanged: (v) => setState(() => _contrast = v),
              ),
            ),
          ],
        );

      case 'ബ്ലർ':
        return Row(
          children: [
            const Text('ബ്ലർ എഫക്റ്റ്:', style: TextStyle(color: Colors.white, fontSize: 12)),
            Expanded(
              child: Slider(
                value: _blurSigma,
                min: 0.0,
                max: 8.0,
                activeColor: Colors.amber,
                onChanged: (v) => setState(() => _blurSigma = v),
              ),
            ),
          ],
        );

      case 'ക്രോപ്പ്':
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _ratioButton('Free', null),
            _ratioButton('1:1 (DP)', 1.0),
            _ratioButton('4:5 (Post)', 4 / 5),
            _ratioButton('16:9', 16 / 9),
          ],
        );

      case 'ടെക്സ്റ്റ്':
        return Row(
          children: [
            Expanded(
              child: TextField(
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'ക്യാപ്ഷൻ അല്ലെങ്കിൽ ടെക്സ്റ്റ് ടൈപ്പ് ചെയ്യുക...',
                  hintStyle: TextStyle(color: Colors.white54, fontSize: 13),
                  isDense: true,
                  border: InputBorder.none,
                ),
                onChanged: (v) => setState(() => _overlayText = v),
              ),
            ),
            _colorDot(Colors.white),
            _colorDot(Colors.amber),
            _colorDot(Colors.redAccent),
            _colorDot(Colors.lightGreenAccent),
          ],
        );

      case 'AI എൻഹാൻസ്':
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              '✨ സ്മാർട്ട് AI ക്വാളിറ്റി എൻഹാൻസ്‌മെന്റ്',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            Switch(
              value: _aiEnhanceEnabled,
              activeThumbColor: Colors.amber,
              onChanged: (v) => setState(() => _aiEnhanceEnabled = v),
            ),
          ],
        );

      case 'ഫ്രെയിംസ്':
        final frames = ['None', 'Gold', 'Kerala', 'Minimal'];
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: frames.map((fr) {
            final active = _activeFrame == fr;
            return ChoiceChip(
              label: Text(fr),
              selected: active,
              selectedColor: Colors.amber,
              labelStyle: TextStyle(
                color: active ? Colors.black : Colors.white,
                fontWeight: FontWeight.bold,
              ),
              backgroundColor: const Color(0xFF3A3A3A),
              onSelected: (_) => setState(() => _activeFrame = fr),
            );
          }).toList(),
        );

      case 'ഓവർലേ':
        final overlays = ['None', 'Vignette', 'Light Leak'];
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: overlays.map((o) {
            final active = _activeOverlay == o;
            return ChoiceChip(
              label: Text(o),
              selected: active,
              selectedColor: Colors.amber,
              labelStyle: TextStyle(
                color: active ? Colors.black : Colors.white,
                fontWeight: FontWeight.bold,
              ),
              backgroundColor: const Color(0xFF3A3A3A),
              onSelected: (_) => setState(() => _activeOverlay = o),
            );
          }).toList(),
        );

      case 'ബ്രഷ്':
        return Row(
          children: [
            const Text('ബ്രഷ് നിറം: ', style: TextStyle(color: Colors.white, fontSize: 12)),
            _colorDot(Colors.amber),
            _colorDot(Colors.white),
            _colorDot(Colors.redAccent),
            _colorDot(Colors.cyanAccent),
            const Spacer(),
            TextButton.icon(
              onPressed: () => setState(() {
                _brushStrokes.clear();
                _strokeColors.clear();
              }),
              icon: const Icon(Icons.clear, size: 16, color: Colors.redAccent),
              label: const Text('മായ്ക്കുക', style: TextStyle(color: Colors.redAccent)),
            ),
          ],
        );

      default:
        return const SizedBox.shrink();
    }
  }

  Widget _ratioButton(String label, double? ratio) {
    final active = _aspectRatio == ratio;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      selectedColor: Colors.amber,
      labelStyle: TextStyle(
        color: active ? Colors.black : Colors.white,
        fontSize: 12,
        fontWeight: FontWeight.bold,
      ),
      backgroundColor: const Color(0xFF3A3A3A),
      onSelected: (_) => setState(() => _aspectRatio = ratio),
    );
  }

  Widget _colorDot(Color color) {
    final active = _selectedTool == 'ടെക്സ്റ്റ്'
        ? _textColor == color
        : _brushColor == color;
    return GestureDetector(
      onTap: () {
        setState(() {
          if (_selectedTool == 'ടെക്സ്റ്റ്') {
            _textColor = color;
          } else {
            _brushColor = color;
          }
        });
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: active ? Colors.white : Colors.transparent,
            width: 2,
          ),
        ),
      ),
    );
  }
}

// ബ്രഷ് സ്ട്രോക്കുകൾ വരയ്ക്കാനുള്ള കസ്റ്റം പെയിന്റർ
class _BrushPainter extends CustomPainter {
  final List<List<Offset>> strokes;
  final List<Color> colors;

  _BrushPainter({required this.strokes, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < strokes.length; i++) {
      final stroke = strokes[i];
      if (stroke.isEmpty) continue;

      final paint = Paint()
        ..color = colors[i]
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4.0
        ..isAntiAlias = true;

      for (int j = 0; j < stroke.length - 1; j++) {
        canvas.drawLine(stroke[j], stroke[j + 1], paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
