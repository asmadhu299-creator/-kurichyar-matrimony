import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import 'admin_support_image_viewer.dart';

class AdminSupportMessageBubble extends StatelessWidget {
  const AdminSupportMessageBubble({super.key, required this.data, required this.uid});
  final Map<String, dynamic> data;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final role = (data['sender_role'] ?? '').toString();
    final mine = role == 'user' && data['sender_uid'] == uid;
    final system = role == 'system';
    final image = data['type'] == 'image' && (data['media_url'] ?? '').toString().isNotEmpty;
    final time = data['created_at'];
    final label = time is Timestamp ? TimeOfDay.fromDateTime(time.toDate()).format(context) : '';
    final messageKey = (data['message_key'] ?? '').toString();
    final bodyText = (system && messageKey.isNotEmpty)
        ? AppStrings.of(context, messageKey)
        : (data['text'] ?? '').toString();
    final content = image
        ? GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => AdminSupportImageViewer(url: data['media_url'].toString()),
            )),
            child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(
              data['media_url'].toString(), width: 220, height: 180, fit: BoxFit.cover,
              errorBuilder: (ctx, __, ___) => Text(AppStrings.of(ctx, 'supportImageOpenFailed')),
            )),
          )
        : Text(bodyText, style: TextStyle(
            color: system ? const Color(0xFF475569) : const Color(0xFF172033),
            fontSize: 14, height: 1.35));
    return Align(
      alignment: system ? Alignment.center : (mine ? Alignment.centerRight : Alignment.centerLeft),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 10),
        padding: image ? const EdgeInsets.all(5) : const EdgeInsets.fromLTRB(12, 9, 12, 6),
        decoration: BoxDecoration(
          color: system ? const Color(0xFFE2E8F0) : (mine ? const Color(0xFFDBEAFE) : Colors.white),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFD8E0EA)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (!mine && !system) Align(alignment: Alignment.centerLeft, child: Text(
            (data['sender_name'] ?? AppStrings.of(context, 'admin')).toString(),
            style: const TextStyle(color: Color(0xFF12336B), fontWeight: FontWeight.w700, fontSize: 11))),
          content,
          if (label.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3),
            child: Text(label, style: const TextStyle(color: Color(0xFF475569), fontSize: 10))),
        ]),
      ),
    );
  }
}
