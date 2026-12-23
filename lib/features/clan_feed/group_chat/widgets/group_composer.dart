import 'dart:io';
import 'package:flutter/material.dart';
import 'group_attachment_picker.dart';
import 'group_voice_note_sheet.dart';

class GroupComposer extends StatefulWidget {
  const GroupComposer({super.key, required this.onText, required this.onMedia, this.replyTo, this.uploadProgress, this.disabled = false});
  final Future<void> Function(String) onText;
  final Future<void> Function(File, String, String, int?) onMedia;
  final Map<String, dynamic>? replyTo;
  final double? uploadProgress;
  final bool disabled;
  @override
  State<GroupComposer> createState() => _GroupComposerState();
}

class _GroupComposerState extends State<GroupComposer> {
  final _controller = TextEditingController();
  bool _emojiOpen = false;
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  Future<void> _attach() async {
    final picked = await GroupAttachmentPicker.pick(context);
    if (picked != null) await widget.onMedia(picked.file, picked.type, picked.name, null);
  }
  Future<void> _voice() async {
    final result = await showGroupVoiceNoteSheet(context);
    if (result != null) await widget.onMedia(result.file, 'audio', 'voice_note.m4a', result.durationSec);
  }
  void _send() {
    final value = _controller.text.trim();
    if (value.isEmpty) return;
    widget.onText(value).then((_) { if (mounted) _controller.clear(); }).catchError((_) {});
  }
  @override
  Widget build(BuildContext context) => SafeArea(top: false, child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (widget.uploadProgress != null) LinearProgressIndicator(value: widget.uploadProgress),
        if (widget.replyTo != null) ListTile(dense: true, title: Text('മറുപടി: ${widget.replyTo!['sender_name'] ?? ''}', style: const TextStyle(color: Color(0xFF172033))), subtitle: Text('${widget.replyTo!['preview'] ?? widget.replyTo!['text'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis)),
        if (_emojiOpen) Wrap(children: ['🙂','❤️','🙏','👍','😂','🎉'].map((e) => TextButton(onPressed: () => _controller.text += e, child: Text(e, style: const TextStyle(fontSize: 22)))).toList()),
        Row(children: [
          IconButton(onPressed: widget.disabled ? null : () => setState(() => _emojiOpen = !_emojiOpen), icon: const Icon(Icons.emoji_emotions_outlined, color: Color(0xFF12336B))),
          IconButton(onPressed: widget.disabled ? null : _attach, icon: const Icon(Icons.attach_file, color: Color(0xFF12336B))),
          Expanded(child: TextField(controller: _controller, enabled: !widget.disabled, minLines: 1, maxLines: 4, style: const TextStyle(color: Color(0xFF172033)), decoration: const InputDecoration(hintText: 'സന്ദേശം എഴുതുക…', hintStyle: TextStyle(color: Color(0xFF64748B)), border: InputBorder.none))),
          IconButton(onPressed: widget.disabled ? null : _voice, icon: const Icon(Icons.mic_none, color: Color(0xFF12336B))),
          IconButton(onPressed: widget.disabled ? null : _send, icon: const Icon(Icons.send, color: Color(0xFF087443))),
        ]),
      ]));
}
