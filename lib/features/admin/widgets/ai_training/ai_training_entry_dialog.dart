import 'package:flutter/material.dart';
import 'ai_knowledge_entry.dart';
import 'ai_training_service.dart';

/// Dialog for adding or editing an AI Knowledge Base entry.
class AiTrainingEntryDialog {
  AiTrainingEntryDialog._();

  static const List<String> categories = [
    'Registration',
    'Tharavadu',
    'Matching',
    'Payment',
    'Rules',
    'General',
  ];

  static Future<void> show({
    required BuildContext context,
    AiKnowledgeEntry? existing,
  }) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    String selectedCat = existing != null && categories.contains(existing.category) ? existing.category : 'General';
    bool isActive = existing?.isActive ?? true;
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(existing == null ? 'Add AI Training Topic' : 'Edit AI Training Topic',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Topic Title', border: OutlineInputBorder()),
                    validator: (v) => (v ?? '').trim().isEmpty ? 'Enter title' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: selectedCat,
                    decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
                    items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (v) => setDialogState(() => selectedCat = v ?? 'General'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: contentCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Content / Guidance Rule', border: OutlineInputBorder()),
                    validator: (v) => (v ?? '').trim().isEmpty ? 'Enter content' : null,
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    title: const Text('Is Active?'),
                    value: isActive,
                    onChanged: (v) => setDialogState(() => isActive = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00154F)),
              onPressed: () async {
                if (!(formKey.currentState?.validate() ?? false)) return;
                final entry = AiKnowledgeEntry(
                  id: existing?.id ?? '',
                  title: titleCtrl.text.trim(),
                  category: selectedCat,
                  content: contentCtrl.text.trim(),
                  isActive: isActive,
                );
                final ok = await AiTrainingService.instance.saveEntry(entry);
                if (ctx.mounted) {
                  Navigator.pop(dialogCtx);
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                    content: Text(ok ? 'AI Training topic saved!' : 'Failed to save entry'),
                    backgroundColor: ok ? Colors.green : Colors.red,
                  ));
                }
              },
              child: const Text('Save', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}
