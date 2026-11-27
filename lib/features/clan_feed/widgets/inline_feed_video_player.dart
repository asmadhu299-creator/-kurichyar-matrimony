import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../clan_feed_post_card.dart';

class InlineFeedVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final bool isLocalFile;
  final int? maxDurationSeconds;

  const InlineFeedVideoPlayer({
    super.key,
    required this.videoUrl,
    this.isLocalFile = false,
    this.maxDurationSeconds = 30,
  });

  @override
  State<InlineFeedVideoPlayer> createState() => _InlineFeedVideoPlayerState();
}

class _InlineFeedVideoPlayerState extends State<InlineFeedVideoPlayer> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _hasError = false;
  bool _isMuted = false;
  String _durationLabel = '0:00';

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    try {
      if (widget.isLocalFile) {
        _controller = VideoPlayerController.file(File(widget.videoUrl));
      } else {
        _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));
      }

      await _controller!.initialize();
      _controller!.setLooping(true);

      final dur = _controller!.value.duration;
      final sec = dur.inSeconds;
      final durStr = '${dur.inMinutes}:${(sec % 60).toString().padLeft(2, '0')}';

      if (mounted) {
        setState(() {
          _isInitialized = true;
          _durationLabel = durStr;
        });
      }
    } catch (e) {
      debugPrint('[InlineFeedVideoPlayer] Error initializing video: $e');
      if (mounted) {
        setState(() => _hasError = true);
      }
    }
  }

  void _togglePlayPause() {
    if (_controller == null || !_isInitialized) return;
    setState(() {
      if (_controller!.value.isPlaying) {
        _controller!.pause();
      } else {
        _controller!.play();
      }
    });
  }

  void _toggleMute() {
    if (_controller == null || !_isInitialized) return;
    setState(() {
      _isMuted = !_isMuted;
      _controller!.setVolume(_isMuted ? 0.0 : 1.0);
    });
  }

  void _openFullScreen() {
    if (_controller != null && _controller!.value.isPlaying) {
      _controller!.pause();
    }
    showDialog(
      context: context,
      builder: (_) => VideoPlayerDialog(videoUrl: widget.videoUrl),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Container(
        height: 200,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.grey.shade900,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off_outlined, color: Colors.white70, size: 36),
              const SizedBox(height: 8),
              const Text(
                'വീഡിയോ ലോഡ് ചെയ്യാൻ കഴിഞ്ഞില്ല',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    _hasError = false;
                    _isInitialized = false;
                  });
                  _initPlayer();
                },
                icon: const Icon(Icons.refresh, size: 16, color: Colors.amber),
                label: const Text('വീണ്ടും ശ്രമിക്കുക', style: TextStyle(color: Colors.amber, fontSize: 11)),
              ),
            ],
          ),
        ),
      );
    }

    if (!_isInitialized || _controller == null) {
      return Container(
        height: 200,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.black87,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Center(
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: Colors.white,
          ),
        ),
      );
    }

    final isPlaying = _controller!.value.isPlaying;
    final aspectRatio = _controller!.value.aspectRatio.clamp(0.7, 1.8);

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Video Surface
          GestureDetector(
            onTap: _togglePlayPause,
            child: AspectRatio(
              aspectRatio: aspectRatio,
              child: VideoPlayer(_controller!),
            ),
          ),

          // Play / Pause Overlay Button
          if (!isPlaying)
            GestureDetector(
              onTap: _togglePlayPause,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: Colors.black45,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 44,
                ),
              ),
            ),

          // Top Badges: Max 30s Chip & Fullscreen Button
          Positioned(
            top: 8,
            left: 8,
            right: 8,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.timer_outlined, size: 12, color: Colors.amberAccent),
                      const SizedBox(width: 4),
                      Text(
                        '$_durationLabel (30s Max)',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Mute / Unmute Button
                    GestureDetector(
                      onTap: _toggleMute,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isMuted ? Icons.volume_off : Icons.volume_up,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Fullscreen Button
                    GestureDetector(
                      onTap: _openFullScreen,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.fullscreen,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
