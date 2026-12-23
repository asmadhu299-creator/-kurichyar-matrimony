import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../localization/app_lang.dart';
import '../localization/app_strings.dart';
import '../localization/script_purity.dart';

/// Zero-mix "Community Notes" card replacing ad banner slots on guest, home, and profile views.
/// Streams the latest Firestore note if available and guards output with [enforceScriptPurity].
class CommunityNotesCard extends StatelessWidget {
  const CommunityNotesCard({super.key, this.margin});
  final EdgeInsetsGeometry? margin;

  static Stream<DocumentSnapshot<Map<String, dynamic>>>? _notesStream() {
    try {
      if (Firebase.apps.isNotEmpty) {
        return FirebaseFirestore.instance
            .collection('system_announcements')
            .doc('latest_notice')
            .snapshots();
      }
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final lang = resolveAppLang(context);
    final title = AppStrings.of(context, 'communityNotesTitle');
    final fallback = AppStrings.of(context, 'communityNotesFallback');
    final stream = _notesStream();

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snap) {
        final data = snap.data?.data();
        final rawNote = (data?['message'] ?? data?['text'] ?? '').toString().trim();
        final localizedRaw = switch (lang) {
          AppLang.ml => (data?['message_ml'] ?? rawNote).toString().trim(),
          AppLang.hi => (data?['message_hi'] ?? rawNote).toString().trim(),
          AppLang.en => (data?['message_en'] ?? rawNote).toString().trim(),
        };
        final body = localizedRaw.isNotEmpty
            ? enforceScriptPurity(localizedRaw, lang, fallback: fallback)
            : fallback;

        return Container(
          width: double.infinity,
          margin: margin ?? const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBF2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE7D3A3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.menu_book_rounded, size: 18, color: Color(0xFF000080)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF000080))),
                    const SizedBox(height: 2),
                    Text(body, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155), height: 1.3)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
