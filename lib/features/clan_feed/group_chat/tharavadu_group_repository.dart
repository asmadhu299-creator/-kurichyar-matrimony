import 'package:cloud_firestore/cloud_firestore.dart';

class TharavaduGroupRepository {
  TharavaduGroupRepository(this.slug);
  final String slug;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get group =>
      _db.collection('tharavadu_groups').doc(slug);
  CollectionReference<Map<String, dynamic>> get messages =>
      group.collection('messages');

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchGroup() => group.snapshots();
  Stream<QuerySnapshot<Map<String, dynamic>>> watchMessages() => messages
      .orderBy('created_at', descending: true)
      .limit(50)
      .snapshots();

  Future<void> ensureGroup(String name, String type, {int? tharavaduId}) async {
    await _db.runTransaction((tx) async {
      if ((await tx.get(group)).exists) return;
      tx.set(group, {
        'tharavadu_name': name,
        'group_type': type,
        'tharavadu_id': tharavaduId,
        'photo_url': '',
        'member_count': 0,
        'announcement_only': false,
        'last_message_preview': '',
        'last_message_at': null,
        'created_at': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> send(Map<String, dynamic> payload, {String? messageId}) async {
    final doc = messageId == null ? messages.doc() : messages.doc(messageId);
    final data = {
      ...payload,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
      'reactions': <String, List<String>>{},
      'is_edited': false,
      'is_deleted': false,
      'deleted_for': <String>[],
    };
    final batch = _db.batch();
    batch.set(doc, data);
    batch.update(group, {
      'last_message_preview': payload['type'] == 'text' ? 'പുതിയ സന്ദേശം' : 'പുതിയ മീഡിയ സന്ദേശം',
      'last_message_at': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> setAnnouncements(bool value) =>
      group.update({'announcement_only': value});
  Future<void> mute(String uid, bool value) => group.update({
        'muted_uids': value
            ? FieldValue.arrayUnion([uid])
            : FieldValue.arrayRemove([uid]),
      });
  Future<void> updatePhoto(String url) => group.update({'photo_url': url});

  Future<void> ensureMember(String uid, Map<String, dynamic> safeMember) async {
    final member = group.collection('members').doc(uid);
    await _db.runTransaction((tx) async {
      final current = await tx.get(member);
      if (current.exists) return;
      tx.set(member, safeMember);
      tx.set(group, {'member_count': FieldValue.increment(1)}, SetOptions(merge: true));
    });
  }
  Stream<QuerySnapshot<Map<String, dynamic>>> watchMembers({bool admin = false}) {
    Query<Map<String, dynamic>> query = group.collection('members');
    if (!admin) {
      query = query.where('is_blocked', isEqualTo: false)
          .where('visibility_mode', isNotEqualTo: 'selected_only')
          .orderBy('visibility_mode');
    }
    return query.orderBy('name').limit(200).snapshots();
  }
}
