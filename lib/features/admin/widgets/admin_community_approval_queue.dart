import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../community/models/community_post.dart';
import 'admin_community_approval_item.dart';

/// Admin approval queue listing all Community submissions with private phones.
class AdminCommunityApprovalQueue extends StatelessWidget {
  const AdminCommunityApprovalQueue({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFCBD5E1)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppStrings.of(context, 'commQueueTitle'),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            StreamBuilder<List<CommunityPost>>(
              stream: CommunityPost.watchAll(activeOnly: false),
              builder: (_, snap) {
                final all = snap.data ?? const <CommunityPost>[];
                final publishedNotices = all
                    .where((p) => p.category == 'obituary' && p.status == 'approved')
                    .toList();
                final items = all
                    .where((p) => p.category != 'obituary' || p.status != 'approved')
                    .toList();
                if (items.isEmpty && publishedNotices.isEmpty) {
                  return Text(
                    AppStrings.of(context, 'commQueueEmpty'),
                    style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
                  );
                }
                return Column(
                  children: [
                    for (final p in items) AdminCommunityApprovalItem(post: p),
                    if (publishedNotices.isNotEmpty) ...[
                      const Divider(),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          AppStrings.of(context, 'commPublishedNoticesTitle'),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final p in publishedNotices) AdminCommunityApprovalItem(post: p),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
