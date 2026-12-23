import 'package:flutter/material.dart';

class GroupMessageActionSheet extends StatelessWidget {
  const GroupMessageActionSheet({super.key, required this.mine, required this.admin, required this.canDeleteAll, required this.canEdit, required this.onAction});
  final bool mine;
  final bool admin;
  final bool canDeleteAll;
  final bool canEdit;
  final ValueChanged<String> onAction;
  static Future<void> show(BuildContext context, {required bool mine, required bool admin, required bool canDeleteAll, required bool canEdit, required ValueChanged<String> onAction}) => showModalBottomSheet<void>(context: context, builder: (_) => GroupMessageActionSheet(mine: mine, admin: admin, canDeleteAll: canDeleteAll, canEdit: canEdit, onAction: onAction));

  @override
  Widget build(BuildContext context) {
    final actions = <(String, String, IconData)>[
      ('reply', 'മറുപടി', Icons.reply), ('react', 'പ്രതികരണം', Icons.emoji_emotions),
      ('copy', 'പകർത്തുക', Icons.copy),
      if (canEdit) ('edit', 'തിരുത്തുക', Icons.edit),
      ('delete_me', 'എനിക്കായി നീക്കുക', Icons.delete_outline),
      if (canDeleteAll) ('delete_all', 'എല്ലാവർക്കുമായി നീക്കുക', Icons.delete),
      ('report', 'റിപ്പോർട്ട് ചെയ്യുക', Icons.flag_outlined),
    ];
    return SafeArea(child: Wrap(children: actions.map((a) => ListTile(
      leading: Icon(a.$3, color: const Color(0xFF12336B)), title: Text(a.$2, style: const TextStyle(color: Color(0xFF172033))),
      onTap: () { Navigator.pop(context); onAction(a.$1); },
    )).toList()));
  }
}
