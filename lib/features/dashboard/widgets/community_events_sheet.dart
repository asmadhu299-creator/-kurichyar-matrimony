import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Community events bottom sheet widget.
class CommunityEventsSheet extends StatelessWidget {
  const CommunityEventsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 4,
            width: 40,
            margin: const EdgeInsets.only(bottom: 16, left: 150, right: 150),
            decoration: BoxDecoration(color: Colors.grey.shade600, borderRadius: BorderRadius.circular(2)),
          ),
          const Text(
            'വരാനിരിക്കുന്ന പരിപാടികൾ (Upcoming Events)',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('community_events').snapshots(),
            builder: (context, snapshot) {
              final docs = snapshot.data?.docs ?? [];
              if (docs.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24.0, horizontal: 16.0),
                  child: Text(
                    'നിലവിൽ പരിപാടികൾ ഒന്നും നിശ്ചയിച്ചിട്ടില്ല.\n(No upcoming events currently)',
                    style: TextStyle(color: Colors.white70, height: 1.4),
                    textAlign: TextAlign.center,
                  ),
                );
              }
              return Column(
                children: docs.map((d) {
                  final data = d.data() as Map<String, dynamic>;
                  final title = (data['title'] ?? data['name'] ?? 'പരിപാടി').toString();
                  final date = (data['date'] ?? data['date_str'] ?? '').toString();
                  final location = (data['location'] ?? data['venue'] ?? '').toString();
                  return Card(
                    color: const Color(0xFF2C2C2C),
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(Icons.event, color: Colors.redAccent),
                      title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        [if (date.isNotEmpty) date, if (location.isNotEmpty) location].join(' • '),
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
