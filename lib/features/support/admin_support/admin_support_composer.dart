import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/localization/app_strings.dart';

class AdminSupportComposer extends StatefulWidget {
  const AdminSupportComposer({
    super.key,
    required this.onSend,
    required this.onImage,
    required this.progress,
    required this.enabled,
  });
  final Future<void> Function(String) onSend;
  final Future<void> Function(File) onImage;
  final double? progress;
  final bool enabled;
  @override
  State<AdminSupportComposer> createState() => _AdminSupportComposerState();
}

class _AdminSupportComposerState extends State<AdminSupportComposer> {
  final _text = TextEditingController();
  final _picker = ImagePicker();
  bool _sending = false;
  @override
  void dispose() { _text.dispose(); super.dispose(); }

  Future<void> _send() async {
    final value = _text.text.trim();
    if (value.isEmpty || _sending || !widget.enabled) return;
    setState(() => _sending = true);
    try { await widget.onSend(value); _text.clear(); } catch (_) {}
    finally { if (mounted) setState(() => _sending = false); }
  }

  Future<void> _pick(ImageSource source) async {
    if (!widget.enabled || _sending) return;
    final picked = await _picker.pickImage(source: source, imageQuality: 88);
    if (picked != null) await widget.onImage(File(picked.path));
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    child: SafeArea(top: false, child: Column(mainAxisSize: MainAxisSize.min, children: [
      if (widget.progress != null) LinearProgressIndicator(value: widget.progress),
      Row(children: [
        PopupMenuButton<ImageSource>(
          tooltip: AppStrings.of(context, 'supportAddPhoto'),
          enabled: widget.enabled && !_sending,
          icon: const Icon(Icons.add_photo_alternate_outlined, color: Color(0xFF12336B)),
          onSelected: _pick,
          itemBuilder: (ctx) => [
            PopupMenuItem(value: ImageSource.gallery, child: Text(AppStrings.of(ctx, 'gallery'))),
            PopupMenuItem(value: ImageSource.camera, child: Text(AppStrings.of(ctx, 'camera'))),
          ],
        ),
        Expanded(child: TextField(
          controller: _text, minLines: 1, maxLines: 4, enabled: widget.enabled && !_sending,
          style: const TextStyle(color: Color(0xFF172033)),
          decoration: InputDecoration(
            hintText: AppStrings.of(context, 'supportMessageHint'),
            hintStyle: const TextStyle(color: Color(0xFF64748B)),
            filled: true, fillColor: const Color(0xFFF1F5F9),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
          ),
          onSubmitted: (_) => _send(),
        )),
        IconButton(
          onPressed: _send, tooltip: AppStrings.of(context, 'supportSend'),
          icon: Icon(_sending ? Icons.hourglass_top : Icons.send_rounded, color: const Color(0xFF12336B)),
        ),
      ]),
    ])),
  );
}
