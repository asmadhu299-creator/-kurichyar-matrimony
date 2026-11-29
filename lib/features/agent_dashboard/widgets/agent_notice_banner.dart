import 'package:flutter/material.dart';

/// Displays active admin/agent notice banner when present in Firestore.
class AgentNoticeBanner extends StatelessWidget {
  final String noticeText;

  const AgentNoticeBanner({super.key, required this.noticeText});

  @override
  Widget build(BuildContext context) {
    if (noticeText.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: Colors.amber.shade200,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          const Icon(Icons.campaign, color: Colors.deepOrange),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              noticeText,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
