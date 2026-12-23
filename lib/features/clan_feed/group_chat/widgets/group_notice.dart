import 'package:flutter/material.dart';

class GroupNotice extends StatelessWidget {
  const GroupNotice(this.text, {super.key, this.onRetry});
  final String text;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFFFF7D6),
        child: ListTile(
          dense: true,
          title: Text(text, style: const TextStyle(color: Color(0xFF713F12))),
          trailing: onRetry == null
              ? null
              : IconButton(onPressed: onRetry, icon: const Icon(Icons.refresh)),
        ),
      );
}
