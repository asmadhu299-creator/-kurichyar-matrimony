import 'package:cloud_firestore/cloud_firestore.dart';

/// Data model representing an AI Knowledge Base entry in Firestore `ai_knowledge_base`.
class AiKnowledgeEntry {
  final String id, title, category, content;
  final bool isActive;
  final DateTime? updatedAt;

  const AiKnowledgeEntry({
    required this.id,
    required this.title,
    required this.category,
    required this.content,
    this.isActive = true,
    this.updatedAt,
  });

  factory AiKnowledgeEntry.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final ts = data['updated_at'] as Timestamp?;
    return AiKnowledgeEntry(
      id: doc.id,
      title: (data['title'] ?? doc.id).toString().trim(),
      category: (data['category'] ?? 'General').toString().trim(),
      content: (data['content'] ?? data['exogamy_rule'] ?? data['approval_rule'] ?? '').toString().trim(),
      isActive: data['is_active'] != false,
      updatedAt: ts?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'title': title,
        'category': category,
        'content': content,
        'is_active': isActive,
        'updated_at': FieldValue.serverTimestamp(),
      };
}
