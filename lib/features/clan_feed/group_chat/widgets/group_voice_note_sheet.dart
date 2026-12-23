import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

class GroupVoiceNoteResult {
  const GroupVoiceNoteResult(this.file, this.durationSec);
  final File file;
  final int durationSec;
}

Future<GroupVoiceNoteResult?> showGroupVoiceNoteSheet(BuildContext context) => showModalBottomSheet<GroupVoiceNoteResult?>(
      context: context, isScrollControlled: true, builder: (_) => const _VoiceNoteSheet());

class _VoiceNoteSheet extends StatefulWidget {
  const _VoiceNoteSheet();
  @override
  State<_VoiceNoteSheet> createState() => _VoiceNoteSheetState();
}

class _VoiceNoteSheetState extends State<_VoiceNoteSheet> {
  final _recorder = AudioRecorder();
  final _player = AudioPlayer();
  Timer? _limit;
  String? _path;
  bool _recording = false;
  DateTime? _startedAt;

  Future<void> _start() async {
    final permission = await Permission.microphone.request();
    if (!permission.isGranted) return;
    final dir = await getTemporaryDirectory();
    _path = '${dir.path}/group_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: _path!);
    _startedAt = DateTime.now();
    setState(() => _recording = true);
    _limit = Timer(const Duration(minutes: 3), _stop);
  }
  Future<void> _stop() async { _limit?.cancel(); _path = await _recorder.stop() ?? _path; if (mounted) setState(() => _recording = false); }
  Future<void> _cancel() async { _limit?.cancel(); if (_recording) await _recorder.cancel(); if (mounted) Navigator.pop(context); }
  @override
  void dispose() { _limit?.cancel(); _recorder.dispose(); _player.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_recording ? 'ശബ്ദം റെക്കോർഡ് ചെയ്യുന്നു… (പരമാവധി 3 മിനിറ്റ്)' : 'വോയ്സ് നോട്ട്', style: const TextStyle(color: Color(0xFF172033), fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),
          if (_path == null) FilledButton.icon(onPressed: _start, icon: const Icon(Icons.mic), label: const Text('റെക്കോർഡ് തുടങ്ങുക'))
          else Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(onPressed: _recording ? _stop : () => _player.play(DeviceFileSource(_path!)), icon: Icon(_recording ? Icons.stop : Icons.play_arrow)),
            TextButton(onPressed: _cancel, child: const Text('റദ്ദാക്കുക')),
            FilledButton(onPressed: _recording ? null : () => Navigator.pop(context, GroupVoiceNoteResult(File(_path!), DateTime.now().difference(_startedAt ?? DateTime.now()).inSeconds.clamp(1, 180).toInt())), child: const Text('അയയ്ക്കുക')),
          ]),
        ])));
}
