import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class GroupVideoTile extends StatefulWidget {
  const GroupVideoTile({super.key, required this.url});
  final String url;
  @override
  State<GroupVideoTile> createState() => _GroupVideoTileState();
}

class _GroupVideoTileState extends State<GroupVideoTile> {
  late final VideoPlayerController _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
  @override
  void initState() {
    super.initState();
    _controller.initialize().then((_) { if (mounted) setState(() {}); });
  }
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => setState(() => _controller.value.isPlaying ? _controller.pause() : _controller.play()),
        child: AspectRatio(
          aspectRatio: _controller.value.isInitialized ? _controller.value.aspectRatio : 16 / 9,
          child: Stack(fit: StackFit.expand, children: [
            if (_controller.value.isInitialized) VideoPlayer(_controller) else const ColoredBox(color: Color(0xFFE2E8F0)),
            if (!_controller.value.isPlaying) const Icon(Icons.play_circle_fill, size: 56, color: Colors.white),
          ]),
        ),
      );
}
