import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/services/app_image_picker.dart';

/// Attachment picker bottom sheet for ChatRoomScreen without mock media.
class ChatAttachmentSheet {
  static void show(
    BuildContext context, {
    required ImagePicker imagePicker,
    required void Function(String path, String type) onSendMedia,
  }) {
    showModalBottomSheet(
      context: context,
      builder: (sheetCtx) {
        return Container(
          padding: const EdgeInsets.all(16),
          height: 160,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _option(Icons.photo, 'ഫോട്ടോ', Colors.blue, () async {
                Navigator.pop(sheetCtx);
                final img = await AppImagePicker.pickFromGallery(
                  context: context,
                );
                if (img != null) onSendMedia(img.path, 'image');
              }),
              _option(Icons.videocam, 'വീഡിയോ', Colors.red, () async {
                Navigator.pop(sheetCtx);
                final vid = await imagePicker.pickVideo(
                  source: ImageSource.gallery,
                );
                if (vid != null) onSendMedia(vid.path, 'video');
              }),
              _option(Icons.mic, 'വോയ്സ്', Colors.green, () {
                Navigator.pop(sheetCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('വോയ്സ് റെക്കോർഡിംഗ് നിലവിൽ ലഭ്യമല്ല'),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  static Widget _option(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: color.withValues(alpha: 0.1),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
