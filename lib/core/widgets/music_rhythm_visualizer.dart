import 'package:flutter/material.dart';

/// സ്പോട്ടിഫൈ / ഇൻസ്റ്റാഗ്രാം മാതൃകയിലുള്ള മ്യൂസിക് റിഥം ഇക്വലൈസർ ബാറുകൾ
class MusicRhythmVisualizer extends StatefulWidget {
  final bool isPlaying;
  final Color color;
  final int barCount;
  final double maxHeight;
  final double barWidth;

  const MusicRhythmVisualizer({
    super.key,
    this.isPlaying = true,
    this.color = Colors.greenAccent,
    this.barCount = 5,
    this.maxHeight = 22.0,
    this.barWidth = 3.5,
  });

  @override
  State<MusicRhythmVisualizer> createState() => _MusicRhythmVisualizerState();
}

class _MusicRhythmVisualizerState extends State<MusicRhythmVisualizer>
    with TickerProviderStateMixin {
  late List<AnimationController> _controllers;

  @override
  void initState() {
    super.initState();
    _initControllers();
  }

  void _initControllers() {
    // വ്യത്യസ്ത സ്പീഡിലും ഫ്രീക്വൻസിയിലും ചാടുന്ന ബാറുകൾ
    _controllers = List.generate(widget.barCount, (index) {
      final controller = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 280 + (index * 110)),
      );
      if (widget.isPlaying) {
        controller.repeat(reverse: true);
      }
      return controller;
    });
  }

  @override
  void didUpdateWidget(covariant MusicRhythmVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        for (final c in _controllers) {
          c.repeat(reverse: true);
        }
      } else {
        for (final c in _controllers) {
          c.animateTo(0.15, duration: const Duration(milliseconds: 200));
        }
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: _controllers.map((controller) {
        return AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            // പാട്ടിന്റെ റിഥം പോലെ ബാറുകളുടെ ഉയരം തത്സമയം മാറിവരുന്നു
            final calculatedHeight = 4.0 + (controller.value * (widget.maxHeight - 4.0));

            return Container(
              width: widget.barWidth,
              height: calculatedHeight,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(2),
                boxShadow: [
                  BoxShadow(
                    color: widget.color.withValues(alpha: 0.3),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            );
          },
        );
      }).toList(),
    );
  }
}
