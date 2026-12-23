import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/models/user_profile.dart';
import 'tharavadu_group_repository.dart';
import 'tharavadu_group_upload_service.dart';

class TharavaduGroupInfoScreen extends StatefulWidget {
  const TharavaduGroupInfoScreen({super.key, required this.repo, required this.user});
  final TharavaduGroupRepository repo;
  final UserProfile user;
  @override
  State<TharavaduGroupInfoScreen> createState() => _TharavaduGroupInfoScreenState();
}

class _TharavaduGroupInfoScreenState extends State<TharavaduGroupInfoScreen> {
  late final _groupStream = widget.repo.watchGroup();
  late final _membersStream = widget.repo.watchMembers(admin: widget.user.isAdmin);
  Future<void> _photo() async {
    if (!widget.user.isAdmin) return;
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    final file = await TharavaduGroupUploadService.compressImage(File(picked.path));
    final url = await TharavaduGroupUploadService.upload(slug: widget.repo.slug, type: 'image', messageId: 'group_photo', file: file, fileName: 'group.jpg', onProgress: (_) {});
    await widget.repo.updatePhoto(url);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ഗ്രൂപ്പ് വിവരം', style: TextStyle(color: Colors.white)), backgroundColor: const Color(0xFF12336B)),
        body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(stream: _groupStream, builder: (context, groupSnap) {
          final group = groupSnap.data?.data() ?? const <String, dynamic>{};
          final muted = Set<String>.from(group['muted_uids'] ?? const []);
          return ListView(padding: const EdgeInsets.all(16), children: [
            Center(child: InkWell(onTap: widget.user.isAdmin ? _photo : null, child: CircleAvatar(radius: 48, backgroundColor: const Color(0xFFE2E8F0), backgroundImage: (group['photo_url'] ?? '').toString().isEmpty ? null : NetworkImage(group['photo_url']), child: (group['photo_url'] ?? '').toString().isEmpty ? const Icon(Icons.account_tree, color: Color(0xFF12336B), size: 34) : null))),
            const SizedBox(height: 10),
            Center(child: Text(group['tharavadu_name']?.toString() ?? widget.repo.slug, style: const TextStyle(color: Color(0xFF172033), fontSize: 20, fontWeight: FontWeight.bold))),
            Center(child: Text('അംഗങ്ങൾ: ${group['member_count'] ?? 0}', style: const TextStyle(color: Color(0xFF334155)))),
            if (widget.user.isAdmin) SwitchListTile(title: const Text('അഡ്മിൻ മാത്രം അറിയിപ്പുകൾ', style: TextStyle(color: Color(0xFF172033))), value: group['announcement_only'] == true, onChanged: widget.repo.setAnnouncements),
            const Divider(),
            const Text('അംഗങ്ങൾ', style: TextStyle(color: Color(0xFF172033), fontWeight: FontWeight.bold)),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: _membersStream, builder: (context, snap) {
              final docs = snap.data?.docs ?? const [];
              final visible = docs.where((d) => widget.user.isAdmin || (d.data()['is_blocked'] != true && d.data()['visibility_mode'] != 'selected_only')).toList();
              return Column(children: visible.map((doc) {
                final data = doc.data();
                return ListTile(leading: CircleAvatar(backgroundImage: (data['photo_url'] ?? '').toString().isEmpty ? null : NetworkImage(data['photo_url']), child: (data['photo_url'] ?? '').toString().isEmpty ? const Icon(Icons.person) : null), title: Text(data['name']?.toString() ?? 'അംഗം', style: const TextStyle(color: Color(0xFF172033))), subtitle: const Text('ഫോൺ നമ്പർ സ്വകാര്യമാണ്', style: TextStyle(color: Color(0xFF64748B))), trailing: widget.user.isAdmin ? Switch(value: muted.contains(doc.id), onChanged: (value) => widget.repo.mute(doc.id, value)) : null);
              }).toList());
            }),
          ]);
        }),
      );
}
