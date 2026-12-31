import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/services/public_contact_sanitizer.dart';
import '../../../core/utils/mock_data.dart';
import 'tharavad_feed_options.dart';

/// Bottom sheet for publishing a new real post into `tharavadu_posts`.
class TharavadFeedCreateSheet {
  static void show(
    BuildContext context, {
    UserProfile? currentUser,
    String? preselectedCategory,
  }) {
    final textCtrl = TextEditingController();
    String? selectedType = preselectedCategory ?? 'newsletter';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('പുതിയ തറവാട്ട് വിശേഷം പങ്കുവെക്കുക',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.indigo)),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(labelText: 'വിഭാഗം', border: OutlineInputBorder()),
                  items: tharavadFeedOptions
                      .map((opt) => DropdownMenuItem<String>(
                            value: opt['type'] as String,
                            child: Text(opt['title'] as String),
                          ))
                      .toList(),
                  onChanged: (val) => setModalState(() => selectedType = val),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: textCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(hintText: 'കുറിപ്പ് എഴുതുക...', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo, foregroundColor: Colors.white),
                    onPressed: () async {
                      final text = PublicContactSanitizer.redact(textCtrl.text.trim());
                      if (text.isEmpty) return;
                      Navigator.pop(ctx);
                      final me = currentUser ?? MockData().currentUser;
                      await FirebaseFirestore.instance.collection('tharavadu_posts').add({
                        'text': text,
                        'message': text,
                        'category': selectedType,
                        'author_name': me?.name.isNotEmpty == true ? me!.name : 'അംഗം',
                        'author_id': me?.id ?? 'guest',
                        'clan_id': me?.motherClanId ?? 0,
                        'created_at': FieldValue.serverTimestamp(),
                      });
                    },
                    child: const Text('പോസ്റ്റ് ചെയ്യുക'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
