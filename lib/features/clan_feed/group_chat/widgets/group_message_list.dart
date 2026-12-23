import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'group_message_bubble.dart';

class GroupMessageList extends StatelessWidget {
  const GroupMessageList({super.key, required this.snapshot, required this.uid, this.onActions});
  final AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snapshot;
  final String uid;
  final void Function(String, Map<String, dynamic>)? onActions;

  String _day(Object? value) {
    final date = value is Timestamp ? value.toDate() : DateTime.now();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day == today) return 'ഇന്ന്';
    if (day == today.subtract(const Duration(days: 1))) return 'ഇന്നലെ';
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    if (snapshot.hasError) return const Center(child: Text('കണക്ഷൻ പ്രശ്നം. വീണ്ടും ശ്രമിക്കുക.', style: TextStyle(color: Color(0xFF991B1B))));
    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
    final docs = snapshot.data!.docs;
    if (docs.isEmpty) return const Center(child: Text('ഇവിടെ ആദ്യ സന്ദേശം അയക്കൂ.', style: TextStyle(color: Color(0xFF334155))));
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: docs.length,
      itemBuilder: (context, index) {
        final doc = docs[index];
        final data = doc.data();
        if (List<String>.from(data['deleted_for'] ?? const []).contains(uid)) return const SizedBox.shrink();
        final mine = data['sender_uid']?.toString() == uid;
        return Column(children: [
          if (index == docs.length - 1 || _day(docs[index + 1].data()['created_at']) != _day(data['created_at']))
            Padding(padding: const EdgeInsets.all(8), child: Chip(label: Text(_day(data['created_at']), style: const TextStyle(color: Color(0xFF172033))))),
          GroupMessageBubble(data: data, mine: mine, onActions: () => onActions?.call(doc.id, data)),
        ]);
      },
    );
  }
}
