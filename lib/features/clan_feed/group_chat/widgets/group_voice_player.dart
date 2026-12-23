import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

class GroupVoicePlayer extends StatefulWidget {
  const GroupVoicePlayer({super.key, required this.url, this.durationSec = 0});
  final String url;
  final int durationSec;
  @override
  State<GroupVoicePlayer> createState() => _GroupVoicePlayerState();
}

class _GroupVoicePlayerState extends State<GroupVoicePlayer> {
  final _player = AudioPlayer();
  StreamSubscription<Duration>? _positionSub;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _duration = Duration(seconds: widget.durationSec);
    _positionSub = _player.onPositionChanged.listen((value) {
      if (mounted) setState(() => _position = value);
    });
    _player.onDurationChanged.listen((value) {
      if (mounted) setState(() => _duration = value);
    });
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = false);
    });
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player.pause();
    } else {
      await _player.play(UrlSource(widget.url));
    }
    if (mounted) setState(() => _playing = !_playing);
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(children: [
        IconButton(onPressed: _toggle, icon: Icon(_playing ? Icons.pause : Icons.play_arrow, color: const Color(0xFF12336B))),
        Expanded(child: Slider(value: _position.inMilliseconds.clamp(0, (_duration.inMilliseconds).clamp(1, 1 << 30)).toDouble(), max: (_duration.inMilliseconds > 0 ? _duration.inMilliseconds : 1).toDouble(), onChanged: (v) => _player.seek(Duration(milliseconds: v.toInt())))),
        Text('${_position.inSeconds}/${_duration.inSeconds}s', style: const TextStyle(color: Color(0xFF334155), fontSize: 11)),
      ]);
}
