import 'package:flutter/material.dart';
import '../../../widgets/tharavadu/in_chat_poll.dart';

/// Single post card inside Tharavadu Feed backed by Firestore data.
class TharavadFeedPostCard extends StatelessWidget {
  final String authorName;
  final String text;
  final String? category;
  final Map<String, dynamic>? pollData;
  final VoidCallback onCommentTap;

  const TharavadFeedPostCard({
    super.key,
    required this.authorName,
    required this.text,
    this.category,
    this.pollData,
    required this.onCommentTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.indigo.shade700,
                  radius: 18,
                  child: Text(authorName.isNotEmpty ? authorName[0] : 'ത',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(authorName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      Text('തറവാട് അംഗം', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                    ],
                  ),
                ),
                if (category != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: Colors.indigo.shade50, borderRadius: BorderRadius.circular(8)),
                    child: Text(category!, style: TextStyle(fontSize: 10, color: Colors.indigo.shade900)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (pollData != null)
              InChatPollWidget(msg: pollData!, isClanMember: true, onVote: (_) {})
            else
              Text(text, style: const TextStyle(fontSize: 13.5, height: 1.4)),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: onCommentTap,
                  icon: const Icon(Icons.comment_outlined, size: 18),
                  label: const Text('കമന്റ്'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
