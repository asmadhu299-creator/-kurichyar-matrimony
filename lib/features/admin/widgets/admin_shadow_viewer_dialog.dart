import 'package:flutter/material.dart';
import '../../../core/backend/canonical_identity.dart';
import '../../../core/services/admin_profile_approval_service.dart';

/// Dialog for adding and removing email UIDs in `allowed_viewer_uids` (Shadow Hide).
class AdminShadowViewerDialog {
  AdminShadowViewerDialog._();

  static Future<void> show({
    required BuildContext context,
    required String docId,
    required String name,
    required List<String> currentList,
    required VoidCallback onChanged,
  }) async {
    final inputCtrl = TextEditingController();
    final list = List<String>.from(currentList);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Allowed Viewers - $name', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'When visibility is set to "Selected Only", only these normalized email UIDs can view this profile in feed or search:',
                  style: TextStyle(fontSize: 12, color: Colors.black87),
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
                          await AdminProfileApprovalService.updateAllowedViewerUids(
                            emailUid: docId,
                            allowedViewerUids: list,
                          );
                          onChanged();
                        }
                      },
                      child: const Text('Add', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (list.isEmpty)
                  const Text('No allowed viewers specified.', style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey))
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: list
                        .map((uid) => Chip(
                              label: Text(uid, style: const TextStyle(fontSize: 11)),
                              backgroundColor: Colors.amber.shade50,
                              deleteIcon: const Icon(Icons.close, size: 14, color: Colors.red),
                              onDeleted: () async {
                                list.remove(uid);
                                setDialogState(() {});
                                await AdminProfileApprovalService.updateAllowedViewerUids(
                                  emailUid: docId,
                                  allowedViewerUids: list,
                                );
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
}
