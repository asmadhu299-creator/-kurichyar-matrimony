import 'package:flutter/material.dart';
import 'ai_knowledge_entry.dart';
import 'ai_training_entry_dialog.dart';
import 'ai_training_service.dart';

/// Card item displaying one AI Knowledge Base topic with high-contrast text and actions.
class AiTrainingCard extends StatelessWidget {
  final AiKnowledgeEntry entry;
  const AiTrainingCard({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1.5,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: entry.isActive ? Colors.indigo.shade100 : Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00154F).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    entry.category,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF00154F)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                ),
                Switch(
                  value: entry.isActive,
                  activeColor: const Color(0xFF16A34A),
                  onChanged: (val) => _toggle(context, val),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              entry.content,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155), height: 1.4),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit, size: 18, color: Colors.blue),
                  onPressed: () => AiTrainingEntryDialog.show(context: context, existing: entry),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                  onPressed: () => _delete(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggle(BuildContext context, bool val) async {
    final ok = await AiTrainingService.instance.toggleActive(entry.id, val);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Topic status updated' : 'Error updating status'),
        duration: const Duration(seconds: 1),
      ));
    }
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await AiTrainingService.instance.deleteEntry(entry.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Topic deleted' : 'Error deleting topic'),
        duration: const Duration(seconds: 1),
      ));
    }
  }
}
