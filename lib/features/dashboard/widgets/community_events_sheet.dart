import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';

/// Community events bottom sheet widget with strict zero-mix localization.
class CommunityEventsSheet extends StatelessWidget {
  const CommunityEventsSheet({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                height: 4, width: 40, margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(color: Colors.grey.shade600, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            Text(
              AppStrings.of(context, 'upcomingEvents'),
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('community_events').snapshots(),
              builder: (context, snapshot) {
                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                    child: Text(
                      AppStrings.of(context, 'noUpcomingEvents'),
                      style: const TextStyle(color: Colors.white70, height: 1.4),
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                return Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: docs.map((d) => _eventTile(context, d.data() as Map<String, dynamic>)).toList(),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      );

  Widget _eventTile(BuildContext context, Map<String, dynamic> data) {
    final title = (data['title'] ?? data['name'] ?? AppStrings.of(context, 'event')).toString();
    final date = (data['date'] ?? data['date_str'] ?? '').toString();
    final location = (data['location'] ?? data['venue'] ?? '').toString();
    return Card(
      color: const Color(0xFF2C2C2C),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const Icon(Icons.event, color: Colors.redAccent),
        title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        subtitle: Text([if (date.isNotEmpty) date, if (location.isNotEmpty) location].join(' • '),
            maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70)),
      ),
    );
  }
}
