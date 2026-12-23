import 'package:flutter/material.dart';
import 'group_document_tile.dart';
import 'group_video_tile.dart';
import 'group_voice_player.dart';

class GroupMediaTile extends StatelessWidget {
  const GroupMediaTile({super.key, required this.data});
  final Map<String, dynamic> data;
  @override
  Widget build(BuildContext context) {
    final type = data['type']?.toString() ?? '';
    final url = data['media_url']?.toString() ?? '';
    if (url.isEmpty) return const SizedBox.shrink();
    if (type == 'audio') return GroupVoicePlayer(url: url, durationSec: data['duration_sec'] as int? ?? 0);
    if (type == 'video') return GroupVideoTile(url: url);
    if (type == 'document') return GroupDocumentTile(url: url, name: data['file_name']?.toString() ?? 'ഫയൽ');
    if (type != 'image') return const SizedBox.shrink();
    return GestureDetector(
      onTap: () => showDialog<void>(context: context, builder: (_) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(children: [Center(child: InteractiveViewer(child: Image.network(url, fit: BoxFit.contain))),
          Positioned(top: 24, right: 12, child: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white))),
        ]),
      )),
      child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(url, height: 190, width: 240, fit: BoxFit.cover)),
    );
  }
}
