import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../tharavadu_group_moderation_service.dart';
import 'group_message_action_sheet.dart';

class GroupMessageActions {
  static Future<void> show(BuildContext context, {
    required String id, required Map<String, dynamic> data, required String uid,
    required bool admin, required TharavaduGroupModerationService service,
    required ValueChanged<Map<String, dynamic>> onReply,
  }) async {
    final mine = data['sender_uid'] == uid;
    final created = data['created_at'] is Timestamp ? (data['created_at'] as Timestamp).toDate() : DateTime.now();
    await GroupMessageActionSheet.show(context, mine: mine, admin: admin,
      canEdit: mine && data['type'] == 'text',
      canDeleteAll: admin || (mine && DateTime.now().difference(created) < const Duration(minutes: 15)),
      onAction: (action) async {
      if (action == 'reply') { onReply({'message_id': id, 'sender_name': data['sender_name'], 'preview': data['text'], 'type': data['type']}); return; }
      if (action == 'copy') { await Clipboard.setData(ClipboardData(text: data['text']?.toString() ?? '')); return; }
      if (action == 'react') { final emoji = await _reaction(context); if (emoji != null) await service.react(id, emoji, uid); return; }
      if (action == 'edit') { final text = await _edit(context, data['text']?.toString() ?? ''); if (text != null) await service.edit(id, text); return; }
      if (action == 'delete_me') { await service.deleteForMe(id, uid); return; }
      if (action == 'delete_all') {
        if (admin || (mine && DateTime.now().difference(created) < const Duration(minutes: 15))) await service.deleteForEveryone(id);
        return;
      }
      if (action == 'report') { final reason = await _edit(context, '', title: 'റിപ്പോർട്ട് കാരണം'); if (reason != null) await service.report(id, uid, reason); }
    });
  }

  static Future<String?> _reaction(BuildContext context) => showDialog<String>(context: context, builder: (_) => AlertDialog(
        title: const Text('പ്രതികരണം തിരഞ്ഞെടുക്കുക'), content: Wrap(children: ['❤️','👍','😂','🙏','🎉'].map((e) => TextButton(onPressed: () => Navigator.pop(context, e), child: Text(e, style: const TextStyle(fontSize: 24)))).toList())));
  static Future<String?> _edit(BuildContext context, String initial, {String title = 'സന്ദേശം തിരുത്തുക'}) async {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(context: context, builder: (_) => AlertDialog(
      title: Text(title), content: TextField(controller: controller, autofocus: true, maxLines: 4),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('റദ്ദാക്കുക')), FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('സംരക്ഷിക്കുക'))],
    )).whenComplete(controller.dispose);
  }
}
