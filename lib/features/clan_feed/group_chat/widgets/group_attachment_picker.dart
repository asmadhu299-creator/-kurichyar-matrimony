import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class GroupPickedAttachment {
  const GroupPickedAttachment(this.file, this.type, this.name);
  final File file;
  final String type;
  final String name;
}

class GroupAttachmentPicker {
  static Future<GroupPickedAttachment?> pick(BuildContext context) async {
    final choice = await showModalBottomSheet<String>(context: context, builder: (_) => const _GroupAttachmentSheet());
    if (choice == null) return null;
    if (choice == 'document') {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'doc', 'docx']);
      final path = result?.files.single.path;
      return path == null ? null : GroupPickedAttachment(File(path), 'document', result!.files.single.name);
    }
    final picker = ImagePicker();
    final media = choice == 'video'
        ? await picker.pickVideo(source: ImageSource.gallery)
        : await picker.pickImage(source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery);
    return media == null ? null : GroupPickedAttachment(File(media.path), choice == 'video' ? 'video' : 'image', media.name);
  }
}

class _GroupAttachmentSheet extends StatelessWidget {
  const _GroupAttachmentSheet();
  @override
  Widget build(BuildContext context) => SafeArea(child: Wrap(children: [
        _item(context, 'camera', Icons.camera_alt, 'ക്യാമറ'),
        _item(context, 'photo', Icons.photo, 'ഗാലറി ചിത്രം'),
        _item(context, 'video', Icons.videocam, 'വീഡിയോ'),
        _item(context, 'document', Icons.description, 'രേഖ (PDF/DOC)'),
      ]));
  Widget _item(BuildContext context, String key, IconData icon, String label) => ListTile(
        leading: Icon(icon, color: const Color(0xFF12336B)), title: Text(label, style: const TextStyle(color: Color(0xFF172033))),
        onTap: () => Navigator.pop(context, key),
      );
}
