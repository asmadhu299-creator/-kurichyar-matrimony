import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../community/models/community_post.dart';
import '../../community/widgets/community_category_helper.dart';

/// Admin composer publishing live posts into Firestore `community_posts`.
class AdminCommunityComposerCard extends StatefulWidget {
  const AdminCommunityComposerCard({super.key});
  @override
  State<AdminCommunityComposerCard> createState() => _AdminCommunityComposerCardState();
}

class _AdminCommunityComposerCardState extends State<AdminCommunityComposerCard> {
  String _category = 'community_events';
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  final _dateCtrl = TextEditingController();
  final _venueCtrl = TextEditingController();
  bool _isPinned = false, _isActive = true, _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose(); _bodyCtrl.dispose();
    _dateCtrl.dispose(); _venueCtrl.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    final ref = CommunityPost.collectionRef;
    final title = _titleCtrl.text.trim();
    if (ref == null || title.isEmpty) return;
    setState(() => _saving = true);
    try {
      await ref.add({
        'category': _category, 'title': title, 'body': _bodyCtrl.text.trim(),
        'event_date': _dateCtrl.text.trim(), 'venue': _venueCtrl.text.trim(),
        'is_pinned': _isPinned, 'is_active': _isActive, 'status': 'approved',
        'created_at': FieldValue.serverTimestamp(),
      });
      _titleCtrl.clear(); _bodyCtrl.clear(); _dateCtrl.clear(); _venueCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context, 'commPublished')), backgroundColor: const Color(0xFF166534)),
        );
      }
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _delete(String id) async {
    final ref = CommunityPost.collectionRef;
    if (ref == null) return;
    await ref.doc(id).delete();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.of(context, 'commDeleted'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFCBD5E1))),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(AppStrings.of(context, 'commAdminTitle'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
            items: [
              for (final c in kCommunityCategories)
                DropdownMenuItem(value: c, child: Text(CommunityCategoryHelper.label(context, c))),
            ],
            onChanged: (v) => setState(() => _category = v ?? 'community_events'),
          ),
          const SizedBox(height: 8),
          TextField(controller: _titleCtrl, decoration: InputDecoration(labelText: AppStrings.of(context, 'commTitleLabel'), border: const OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _bodyCtrl, maxLines: 3, decoration: InputDecoration(labelText: AppStrings.of(context, 'commBodyLabel'), border: const OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: _dateCtrl, decoration: InputDecoration(labelText: AppStrings.of(context, 'commDateLabel'), border: const OutlineInputBorder(), isDense: true))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _venueCtrl, decoration: InputDecoration(labelText: AppStrings.of(context, 'commVenueLabel'), border: const OutlineInputBorder(), isDense: true))),
          ]),
          SwitchListTile.adaptive(contentPadding: EdgeInsets.zero, dense: true, title: Text(AppStrings.of(context, 'commPinnedToggle')), value: _isPinned, onChanged: (v) => setState(() => _isPinned = v)),
          SwitchListTile.adaptive(contentPadding: EdgeInsets.zero, dense: true, title: Text(AppStrings.of(context, 'commActiveToggle')), value: _isActive, onChanged: (v) => setState(() => _isActive = v)),
          ElevatedButton.icon(onPressed: _saving ? null : _publish, icon: const Icon(Icons.publish_rounded), label: Text(AppStrings.of(context, 'commPublish')),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF000080), foregroundColor: Colors.white)),
          const Divider(height: 20),
          StreamBuilder<List<CommunityPost>>(
            stream: CommunityPost.watchAll(activeOnly: false),
            builder: (_, snap) => Column(children: [
              for (final p in snap.data ?? const <CommunityPost>[])
                ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(p.category), trailing: IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => _delete(p.id))),
            ]),
          ),
        ]),
      ),
    );
  }
}
