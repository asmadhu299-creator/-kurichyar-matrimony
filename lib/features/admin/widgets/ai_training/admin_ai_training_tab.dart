import 'package:flutter/material.dart';
import 'ai_knowledge_entry.dart';
import 'ai_training_card.dart';
import 'ai_training_entry_dialog.dart';
import 'ai_training_service.dart';

/// Admin Tab for managing `ai_knowledge_base` entries with live sync and search.
class AdminAiTrainingTab extends StatefulWidget {
  const AdminAiTrainingTab({super.key});

  @override
  State<AdminAiTrainingTab> createState() => _AdminAiTrainingTabState();
}

class _AdminAiTrainingTabState extends State<AdminAiTrainingTab> {
  String _searchQuery = '';
  String _selectedCategory = 'All';

  @override
  void initState() {
    super.initState();
    AiTrainingService.instance.seedStarterEntriesIfEmpty();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search AI training topics...',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00154F),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                onPressed: () => AiTrainingEntryDialog.show(context: context),
                icon: const Icon(Icons.add, size: 18, color: Colors.white),
                label: const Text('Add Topic', style: TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<AiKnowledgeEntry>>(
            stream: AiTrainingService.instance.streamEntries(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final list = snapshot.data!.where((e) {
                if (_searchQuery.isNotEmpty &&
                    !e.title.toLowerCase().contains(_searchQuery) &&
                    !e.content.toLowerCase().contains(_searchQuery)) {
                  return false;
                }
                if (_selectedCategory != 'All' && e.category != _selectedCategory) return false;
                return true;
              }).toList();

              if (list.isEmpty) {
                return const Center(child: Text('No AI training entries found.'));
              }

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: list.length,
                itemBuilder: (ctx, i) => AiTrainingCard(entry: list[i]),
              );
            },
          ),
        ),
      ],
    );
  }
}
