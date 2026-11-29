import 'package:flutter/material.dart';

/// Renders an individual chat message bubble in the fallback chat room.
class ChatMessageBubble extends StatelessWidget {
  final Map<String, dynamic> msg;

  const ChatMessageBubble({super.key, required this.msg});

  @override
  Widget build(BuildContext context) {
    final bool isMe = msg['sender'] == 'You';
    final bool isSystem = msg['sender'] == 'System';

    if (isSystem) {
      return Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3CD),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFFEEBA)),
          ),
          child: Text(
            msg['content']?.toString() ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF856404),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    final type = msg['type']?.toString() ?? 'text';
    final content = msg['content']?.toString() ?? '';
    final String displayLabel = type == 'image'
        ? '📷 Photo Attached'
        : type == 'video'
            ? '🎥 Video Attached'
            : type == 'audio'
                ? '🎤 Audio Note Attached'
                : content;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isMe ? Colors.indigo.shade100 : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(displayLabel, style: const TextStyle(fontSize: 15)),
            const SizedBox(height: 4),
            Text(
              msg['time']?.toString() ?? '',
              style: const TextStyle(fontSize: 10, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}
