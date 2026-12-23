import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'group_media_tile.dart';

class GroupMessageBubble extends StatelessWidget {
  const GroupMessageBubble({super.key, required this.data, required this.mine, this.onActions});
  final Map<String, dynamic> data;
  final bool mine;
  final VoidCallback? onActions;
  @override
  Widget build(BuildContext context) {
    final deleted = data['is_deleted'] == true;
    final text = deleted ? 'സന്ദേശം നീക്കം ചെയ്തു' : data['text']?.toString() ?? '';
    final time = data['created_at'];
    final stamp = time is Timestamp ? time.toDate() : (time is DateTime ? time : DateTime.now());
    return GestureDetector(
      onLongPress: deleted ? null : onActions,
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 320),
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: mine ? const Color(0xFFDDF4E7) : Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (!mine) Row(children: [
              CircleAvatar(radius: 12, backgroundImage: (data['sender_photo_url'] ?? '').toString().isEmpty ? null : NetworkImage(data['sender_photo_url']), child: (data['sender_photo_url'] ?? '').toString().isEmpty ? const Icon(Icons.person, size: 14) : null),
              const SizedBox(width: 6),
              Text(data['sender_name']?.toString() ?? 'അംഗം', style: const TextStyle(color: Color(0xFF12336B), fontWeight: FontWeight.bold, fontSize: 12)),
            ]),
            if (data['reply_to'] is Map) Text('↪ ${data['reply_to']['sender_name'] ?? ''}: ${data['reply_to']['preview'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF475569), fontSize: 11)),
            if (!deleted && (data['media_url'] ?? '').toString().isNotEmpty) GroupMediaTile(data: data),
            if (text.isNotEmpty) Text(text, style: const TextStyle(color: Color(0xFF172033), fontSize: 15)),
            if (data['reactions'] is Map && (data['reactions'] as Map).isNotEmpty) Wrap(spacing: 4, children: (data['reactions'] as Map).entries.where((e) => (e.value as List).isNotEmpty).map((e) => Chip(label: Text('${e.key} ${(e.value as List).length}', style: const TextStyle(color: Color(0xFF172033), fontSize: 11)))).toList()),
            const SizedBox(height: 3),
            Align(alignment: Alignment.bottomRight, child: Text('${stamp.hour.toString().padLeft(2, '0')}:${stamp.minute.toString().padLeft(2, '0')}${data['is_edited'] == true ? ' • തിരുത്തി' : ''} ${mine ? '✓✓' : ''}', style: const TextStyle(color: Color(0xFF475569), fontSize: 10))),
          ]),
        ),
      ),
    );
  }
}
