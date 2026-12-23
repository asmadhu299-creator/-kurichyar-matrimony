import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'ai_knowledge_entry.dart';

/// Service managing CRUD operations and starter seeding for `ai_knowledge_base`.
class AiTrainingService {
  AiTrainingService._();
  static final AiTrainingService instance = AiTrainingService._();

  static CollectionReference<Map<String, dynamic>>? get _collection =>
      Firebase.apps.isNotEmpty ? FirebaseFirestore.instance.collection('ai_knowledge_base') : null;

  Stream<List<AiKnowledgeEntry>> streamEntries() {
    if (_collection == null) return Stream.value([]);
    return _collection!.snapshots().map((snap) => snap.docs.map((doc) => AiKnowledgeEntry.fromFirestore(doc)).toList());
  }

  Future<void> seedStarterEntriesIfEmpty() async {
    if (_collection == null) return;
    try {
      final snap = await _collection!.get();
      if (snap.docs.isEmpty) {
        final starter = [
          {
            'title': 'App Overview & Community Mission',
            'category': 'General',
            'content': 'Kurichiyar Matrimony is a community platform connecting Wayanad Kurichiyar families adhering to traditional custom rules.',
            'is_active': true,
            'updated_at': FieldValue.serverTimestamp(),
          },
          {
            'title': 'Email UID Login & Approval Flow',
            'category': 'Registration',
            'content': 'Signups generate a canonical email-derived UID. After profile completion, members enter WaitingScreen pending Admin approval.',
            'is_active': true,
            'updated_at': FieldValue.serverTimestamp(),
          },
          {
            'title': 'Tharavadu Group A <-> Group B Rule',
            'category': 'Tharavadu',
            'content': 'Marriage is strictly exogamous between Panthi (Group A) and Bandhu (Group B). Same-mother Tharavadu marriages are prohibited.',
            'is_active': true,
            'updated_at': FieldValue.serverTimestamp(),
          },
          {
            'title': 'Support Contact & Helpdesk',
            'category': 'Support',
            'content': 'Support phone, email, and website details configured by Admin in settings sync dynamically to helpdesk and footer.',
            'is_active': true,
            'updated_at': FieldValue.serverTimestamp(),
          },
        ];
        for (final item in starter) {
          await _collection!.add(item);
        }
      }
    } catch (_) {}
  }

  Future<bool> saveEntry(AiKnowledgeEntry entry) async {
    if (_collection == null) return false;
    try {
      if (entry.id.isNotEmpty) {
        await _collection!.doc(entry.id).set(entry.toMap(), SetOptions(merge: true));
      } else {
        await _collection!.add(entry.toMap());
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> toggleActive(String id, bool newStatus) async {
    if (_collection == null) return false;
    try {
      await _collection!.doc(id).update({'is_active': newStatus, 'updated_at': FieldValue.serverTimestamp()});
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteEntry(String id) async {
    if (_collection == null) return false;
    try {
      await _collection!.doc(id).delete();
      return true;
    } catch (_) {
      return false;
    }
  }
}
