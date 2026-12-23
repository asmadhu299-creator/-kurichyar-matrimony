import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import 'admin_support_message_bubble.dart';

class AdminSupportMessageList extends StatelessWidget {
  const AdminSupportMessageList({
    super.key,
    required this.stream,
    required this.uid,
    required this.onRetry,
  });
  final Stream<QuerySnapshot<Map<String, dynamic>>> stream;
  final String uid;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(AppStrings.of(context, 'supportLoadFailed'),
                  style: const TextStyle(color: Color(0xFF172033))),
              TextButton(onPressed: onRetry, child: Text(AppStrings.of(context, 'retry'))),
            ]));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return Center(child: Text(AppStrings.of(context, 'supportEmptyPrompt'),
                style: const TextStyle(color: Color(0xFF334155))));
          }
          return ListView.builder(
            reverse: true, padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final data = docs[i].data();
              final date = _date(data['created_at']);
              final olderDate = i + 1 < docs.length ? _date(docs[i + 1].data()['created_at']) : null;
              return Column(children: [
                AdminSupportMessageBubble(data: data, uid: uid),
                if (date != null && (olderDate == null || !_sameDay(date, olderDate)))
                  _DateDivider(date: date),
              ]);
            },
          );
        },
      );

  static DateTime? _date(Object? value) => value is Timestamp ? value.toDate() : null;
  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
}

class _DateDivider extends StatelessWidget {
  const _DateDivider({required this.date});
  final DateTime date;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = date.year == now.year && date.month == now.month && date.day == now.day;
    final previous = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 1));
    final yesterday = date.year == previous.year && date.month == previous.month && date.day == previous.day;
    final text = today
        ? AppStrings.of(context, 'today')
        : (yesterday ? AppStrings.of(context, 'yesterday') : '${date.day}/${date.month}/${date.year}');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Chip(
        label: Text(text, style: const TextStyle(color: Color(0xFF334155), fontSize: 11)),
        backgroundColor: const Color(0xFFE2E8F0),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
