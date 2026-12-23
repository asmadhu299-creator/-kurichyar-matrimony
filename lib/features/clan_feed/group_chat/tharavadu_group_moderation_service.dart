import 'package:cloud_firestore/cloud_firestore.dart';

class TharavaduGroupModerationService {
  TharavaduGroupModerationService(this.groupPath);
  final DocumentReference<Map<String, dynamic>> groupPath;

  CollectionReference<Map<String, dynamic>> get _messages =>
      groupPath.collection('messages');

  Future<void> edit(String id, String text) => _messages.doc(id).update({
        'text': text,
        'is_edited': true,
        'updated_at': FieldValue.serverTimestamp(),
      });

  Future<void> deleteForMe(String id, String uid) =>
      _messages.doc(id).update({'deleted_for': FieldValue.arrayUnion([uid])});

  Future<void> deleteForEveryone(String id) => _messages.doc(id).update({
        'is_deleted': true,
        'text': '',
        'media_url': null,
        'updated_at': FieldValue.serverTimestamp(),
      });

  Future<void> react(String id, String emoji, String uid) async {
    final ref = _messages.doc(id);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final reactions = Map<String, dynamic>.from(snap.data()?['reactions'] ?? {});
      final users = List<String>.from(reactions[emoji] ?? const []);
      users.contains(uid) ? users.remove(uid) : users.add(uid);
      reactions[emoji] = users;
      tx.update(ref, {'reactions': reactions});
    });
  }

  Future<void> report(String id, String uid, String reason) =>
      groupPath.firestore.collection('group_message_reports').add({
        'group_id': groupPath.id,
        'message_id': id,
        'reporter_uid': uid,
        'reason': reason,
        'created_at': FieldValue.serverTimestamp(),
        'status': 'open',
      });
}
