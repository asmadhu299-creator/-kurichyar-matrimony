import 'package:flutter/material.dart';
import '../../../core/backend/canonical_identity.dart';
import '../../../core/services/admin_profile_approval_service.dart';

/// Manage access lists for `curated_match_uids` and `photo_allowed_uids`.
class AdminAccessListDialog {
  AdminAccessListDialog._();

  static Future<void> show({
    required BuildContext context,
    required String docId,
    required String title,
    required String fieldKey,
    required List<String> currentList,
    required String name,
    required VoidCallback onChanged,
  }) async {
    final inputCtrl = TextEditingController();
    final list = List<String>.from(currentList);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('$title - $name', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fieldKey == 'curated_match_uids'
                      ? 'When non-empty, only these email UIDs appear in this user\'s feed and search:'
                      : 'When non-empty, only these email UIDs can view clear photos of this user:',
                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: inputCtrl,
                        decoration: const InputDecoration(
                          hintText: 'user@gmail.com',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00154F)),
                      onPressed: () async {
                        final val = inputCtrl.text.trim();
                        final clean = CanonicalIdentity.normalizeEmail(val).isNotEmpty
                            ? CanonicalIdentity.normalizeEmail(val)
                            : val.toLowerCase();
                        if (clean.isNotEmpty && !list.contains(clean)) {
                          list.add(clean);
                          inputCtrl.clear();
                          setDialogState(() {});
                          await _save(docId, fieldKey, list);
                          onChanged();
                        }
                      },
                      child: const Text('Add', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (list.isEmpty)
                  const Text('List is empty (Unrestricted / All Allowed)',
                      style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey))
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: list
                        .map((uid) => Chip(
                              label: Text(uid, style: const TextStyle(fontSize: 11)),
                              backgroundColor: Colors.blue.shade50,
                              deleteIcon: const Icon(Icons.close, size: 14, color: Colors.red),
                              onDeleted: () async {
                                list.remove(uid);
                                setDialogState(() {});
                                await _save(docId, fieldKey, list);
                                onChanged();
                              },
                            ))
                        .toList(),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> _save(String docId, String fieldKey, List<String> list) async {
    if (fieldKey == 'curated_match_uids') {
      await AdminProfileApprovalService.updateCuratedMatchUids(
        emailUid: docId,
        curatedMatchUids: list,
      );
    } else {
      await AdminProfileApprovalService.updatePhotoAllowedUids(
        emailUid: docId,
        photoAllowedUids: list,
      );
    }
  }
}
