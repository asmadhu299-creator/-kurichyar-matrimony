import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class GroupDocumentTile extends StatefulWidget {
  const GroupDocumentTile({super.key, required this.url, required this.name});
  final String url;
  final String name;
  @override
  State<GroupDocumentTile> createState() => _GroupDocumentTileState();
}

class _GroupDocumentTileState extends State<GroupDocumentTile> {
  bool _busy = false;
  Future<void> _open() async {
    setState(() => _busy = true);
    try {
      final dir = await getTemporaryDirectory();
      final path = p.join(dir.path, widget.name.replaceAll(RegExp(r'[^\w. -]'), '_'));
      await Dio().download(widget.url, path);
      await OpenFilex.open(path);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
  @override
  Widget build(BuildContext context) => ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.insert_drive_file, color: Color(0xFF12336B)),
        title: Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF172033))),
        trailing: _busy ? const CircularProgressIndicator() : const Icon(Icons.download),
        onTap: _busy ? null : _open,
      );
}
