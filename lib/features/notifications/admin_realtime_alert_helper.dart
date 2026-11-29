import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../core/services/notification_match_helper.dart';
import '../../core/utils/mock_data.dart';
import '../../core/widgets/kurichiyar_matrimony_app.dart';
import '../support/user_support_chat_screen.dart';

/// Listens in real time for new unread Admin messages/photos and alerts the user immediately.
class AdminRealtimeAlertHelper {
  AdminRealtimeAlertHelper._();
  static final AdminRealtimeAlertHelper instance = AdminRealtimeAlertHelper._();

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  final Set<String> _shownMessageIds = {};
  bool _initialLoadDone = false;

  void startListening() {
    if (Firebase.apps.isEmpty) return;
    _sub?.cancel();
    _initialLoadDone = false;

    _sub = FirebaseFirestore.instance
        .collection('support_messages')
        .where('is_from_admin', isEqualTo: true)
        .where('read_by_user', isEqualTo: false)
        .snapshots()
        .listen((snapshot) {
      if (!_initialLoadDone) {
        for (final doc in snapshot.docs) {
          _shownMessageIds.add(doc.id);
        }
        _initialLoadDone = true;
        return;
      }

      for (final change in snapshot.docChanges) {
        if (change.type != DocumentChangeType.added) continue;
        final docId = change.doc.id;
        if (_shownMessageIds.contains(docId)) continue;
        final data = change.doc.data();
        if (data == null || !NotificationMatchHelper.matchesCurrentUser(data)) continue;
        _shownMessageIds.add(docId);
        _showRealtimeBanner(data);
      }
    }, onError: (e) {
      debugPrint('[AdminRealtimeAlertHelper] notice: $e');
    });
  }

  void _showRealtimeBanner(Map<String, dynamic> data) {
    final navContext = appNavigatorKey.currentContext;
    if (navContext == null || !navContext.mounted) return;
    final hasImage = (data['image_url'] ?? data['photo_url'] ?? '').toString().trim().isNotEmpty;
    final text = (data['message'] ?? '').toString().trim();
    final preview = text.isNotEmpty
        ? text
        : (hasImage ? 'അഡ്മിനിൽ നിന്ന് പുതിയ ഫോട്ടോ ലഭിച്ചു' : 'അഡ്മിനിൽ നിന്ന് പുതിയ സന്ദേശം');

    final messenger = ScaffoldMessenger.maybeOf(navContext);
    messenger?.showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF000080),
        duration: const Duration(seconds: 5),
        content: Row(
          children: [
            Icon(hasImage ? Icons.photo : Icons.mark_chat_unread, color: Colors.amberAccent, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis)),
          ],
        ),
        action: SnackBarAction(
          label: 'തുറക്കുക',
          textColor: Colors.amberAccent,
          onPressed: () {
            final uid = MockData().currentUser?.id ?? (data['user_id'] ?? '').toString();
            final name = MockData().currentUser?.name ?? 'User';
            appNavigatorKey.currentState?.push(
              MaterialPageRoute(
                builder: (_) => UserSupportChatScreen(userId: uid, userName: name),
              ),
            );
          },
        ),
      ),
    );
  }

  void stopListening() {
    _sub?.cancel();
    _sub = null;
  }
}
