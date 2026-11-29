import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/mock_data.dart';
import 'tharavad_feed_empty_view.dart';
import 'tharavad_feed_modals.dart';
import 'tharavad_feed_post_card.dart';

/// Firestore-backed feed stream list for TharavadFeedScreen (no sample fallbacks).
class TharavadFeedBody extends StatelessWidget {
  final Stream<QuerySnapshot<Map<String, dynamic>>>? stream;
  final String? selectedCategory;
  final String? tharavaduId;
  final UserProfile? currentUser;

  const TharavadFeedBody({
    super.key,
    required this.stream,
    required this.selectedCategory,
    required this.tharavaduId,
    required this.currentUser,
  });

  @override
  Widget build(BuildContext context) {
    if (stream == null) return const TharavadFeedEmptyView();
    final tid = tharavaduId ??
        currentUser?.motherClanId.toString() ??
        MockData().currentUser?.motherClanId.toString() ??
        'all';
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = (snap.data?.docs ?? []).where((doc) {
          final data = doc.data();
          if (selectedCategory != null &&
              (data['category'] ?? data['type'])?.toString() != selectedCategory) {
            return false;
          }
          final cid = data['clan_id']?.toString();
          return !(tid != 'all' && tid.isNotEmpty && cid != null && cid != '0' && cid != tid);
        }).toList();
        if (docs.isEmpty) return const TharavadFeedEmptyView();
        return ListView.builder(
          padding: const EdgeInsets.only(top: 8, bottom: 80),
          itemCount: docs.length,
          itemBuilder: (_, i) {
            final post = docs[i].data();
            final author = post['author_name']?.toString() ?? 'കുടുംബാംഗം';
            return TharavadFeedPostCard(
              authorName: author,
              text: post['text']?.toString() ?? post['message']?.toString() ?? '',
              category: post['category']?.toString(),
              pollData: post['message_type'] == 'POLL' ? post : null,
              onCommentTap: () => TharavadFeedModals.showComments(context, author),
            );
          },
        );
      },
    );
  }
}
