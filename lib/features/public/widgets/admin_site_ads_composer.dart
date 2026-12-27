import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../../core/config/admin_config.dart';
import '../../../core/localization/app_strings.dart';

/// Compact Admin-only composer publishing live ads/YouTube promos to `site_ads`.
/// Hidden automatically for non-admin visitors.
class AdminSiteAdsComposer extends StatefulWidget {
  const AdminSiteAdsComposer({super.key});

  @override
  State<AdminSiteAdsComposer> createState() => _AdminSiteAdsComposerState();
}

class _AdminSiteAdsComposerState extends State<AdminSiteAdsComposer> {
  final _titleCtrl = TextEditingController();
  final _ytCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _ytCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  bool get _isAdmin {
    if (Firebase.apps.isEmpty) return false;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    return AdminConfig.isSuperAdmin(email: user.email, phone: user.phoneNumber);
  }

  Future<void> _publish() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty || Firebase.apps.isEmpty) return;
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance.collection('site_ads').add({
        'title': title,
        'youtube_url': _ytCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'is_active': true,
        'created_at': FieldValue.serverTimestamp(),
      });
      _titleCtrl.clear();
      _ytCtrl.clear();
      _descCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context, 'settingsSavedMsg')), backgroundColor: const Color(0xFF166534)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAdmin) return const SizedBox.shrink();
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFCBD5E1))),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(AppStrings.of(context, 'youtubeTitleLabel'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
          const SizedBox(height: 8),
          TextField(controller: _titleCtrl, decoration: InputDecoration(labelText: AppStrings.of(context, 'commTitleLabel'), border: const OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _ytCtrl, decoration: InputDecoration(labelText: AppStrings.of(context, 'youtubeUrlLabel'), border: const OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _descCtrl, maxLines: 2, decoration: InputDecoration(labelText: AppStrings.of(context, 'commBodyLabel'), border: const OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: _saving ? null : _publish,
            icon: const Icon(Icons.publish_rounded, size: 18),
            label: Text(AppStrings.of(context, 'commPublish')),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF000080), foregroundColor: Colors.white),
          ),
        ]),
      ),
    );
  }
}
