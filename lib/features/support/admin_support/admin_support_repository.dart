import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/localization/app_lang.dart';
import '../../../core/localization/app_strings.dart';

class AdminSupportRepository {
  AdminSupportRepository(this.uid, this.email);
  final String uid;
  final String email;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>> get thread =>
      _db.collection('admin_support_chats').doc(uid);
  CollectionReference<Map<String, dynamic>> get messages =>
      thread.collection('messages');

  Stream<QuerySnapshot<Map<String, dynamic>>> watchMessages() => messages
      .orderBy('created_at', descending: true)
      .limit(100)
      .snapshots();

  Future<String> open(User user, {required String defaultName}) async {
    final profile = await _db.collection('kurichiyar_profiles').doc(uid).get();
    final data = profile.data() ?? const <String, dynamic>{};
    final name = _text(data, ['name', 'full_name', 'display_name']);
    final fallback = name.isEmpty ? defaultName : name;
    final now = FieldValue.serverTimestamp();
    await _db.runTransaction((tx) async {
      final current = await tx.get(thread);
      if (!current.exists) {
        tx.set(thread, {
          'user_uid': uid, 'user_name': fallback,
          'user_email': email, 'user_tharavadu': _text(data, ['tharavadu', 'tharavadu_name', 'mother_tharavadu']),
          'user_photo_url': _text(data, ['photo_url', 'photoUrl']),
          'last_message_preview': '', 'last_sender': 'user',
          'last_message_at': now, 'unread_by_admin': 0, 'unread_by_user': 0,
          'status': 'open', 'updated_at': now,
        });
      } else if ((current.data()?['unread_by_user'] as num? ?? 0) > 0) {
        tx.update(thread, {'unread_by_user': 0, 'updated_at': now});
      }
    });
    return fallback;
  }

  Future<void> send(String name, {String text = '', String imageUrl = '', String? messageId}) async {
    final image = imageUrl.isNotEmpty;
    final body = image ? '' : text.trim();
    if (body.isEmpty && !image) return;
    final lang = activeAppLang();
    final batch = _db.batch();
    final doc = messageId == null ? messages.doc() : messages.doc(messageId);
    batch.set(doc, {
      'sender_uid': uid, 'sender_role': 'user', 'sender_name': name,
      'type': image ? 'image' : 'text', 'text': body, 'media_url': imageUrl,
      'created_at': FieldValue.serverTimestamp(), 'read': false,
    });
    batch.update(thread, {
      'last_message_preview': image ? AppStrings.byLang(lang, 'supportPhotoSent') : body,
      'last_sender': 'user', 'last_message_at': FieldValue.serverTimestamp(),
      'unread_by_admin': FieldValue.increment(1), 'status': 'open',
      'updated_at': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    await _maybeAutoReply();
  }

  Future<void> _maybeAutoReply() async {
    final id = messages.doc();
    final lang = activeAppLang();
    await _db.runTransaction((tx) async {
      final snap = await tx.get(thread);
      final last = snap.data()?['last_auto_reply_at'];
      if (last is Timestamp && DateTime.now().difference(last.toDate()).inHours < 6) return;
      tx.set(id, {
        'sender_uid': uid, 'sender_role': 'system',
        'sender_name': AppStrings.byLang(lang, 'adminSupport'),
        'type': 'system', 'message_key': 'supportAutoReply',
        'text': AppStrings.byLang(lang, 'supportAutoReply'),
        'media_url': '', 'created_at': FieldValue.serverTimestamp(), 'read': true,
      });
      tx.update(thread, {'last_auto_reply_at': FieldValue.serverTimestamp(), 'updated_at': FieldValue.serverTimestamp()});
    });
  }

  static String _text(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = (data[key] ?? '').toString().trim();
      if (value.isNotEmpty) return value;
    }
    return '';
  }
}
