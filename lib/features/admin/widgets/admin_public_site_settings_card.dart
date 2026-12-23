import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../public/models/public_site_config.dart';

/// Compact Admin Settings card synced to Firestore `site_config/public_settings`.
class AdminPublicSiteSettingsCard extends StatefulWidget {
  const AdminPublicSiteSettingsCard({super.key});
  @override
  State<AdminPublicSiteSettingsCard> createState() => _AdminPublicSiteSettingsCardState();
}

class _AdminPublicSiteSettingsCardState extends State<AdminPublicSiteSettingsCard> {
  final _apkCtrl = TextEditingController();
  final _playCtrl = TextEditingController();
  final _ytUrlCtrl = TextEditingController();
  final _ytTitleCtrl = TextEditingController();
  bool _registerOnly = true, _saving = false, _loaded = false;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() {
    _apkCtrl.dispose(); _playCtrl.dispose();
    _ytUrlCtrl.dispose(); _ytTitleCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final ref = PublicSiteConfig.docRef;
    if (ref == null) return;
    try {
      final cfg = PublicSiteConfig.fromMap((await ref.get()).data());
      if (!mounted) return;
      setState(() {
        _apkCtrl.text = cfg.apkUrl; _playCtrl.text = cfg.playStoreUrl;
        _ytUrlCtrl.text = cfg.youtubeUrl; _ytTitleCtrl.text = cfg.youtubeTitle;
        _registerOnly = cfg.registerOnly; _loaded = true;
      });
    } catch (_) { if (mounted) setState(() => _loaded = true); }
  }

  Future<void> _save() async {
    final ref = PublicSiteConfig.docRef;
    if (ref == null) return;
    setState(() => _saving = true);
    try {
      final cfg = PublicSiteConfig(
        apkUrl: _apkCtrl.text, playStoreUrl: _playCtrl.text,
        youtubeUrl: _ytUrlCtrl.text, youtubeTitle: _ytTitleCtrl.text,
        registerOnly: _registerOnly,
      );
      await ref.set(cfg.toMap(), SetOptions(merge: true));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context, 'settingsSavedMsg')), backgroundColor: Colors.green.shade700),
        );
      }
    } finally { if (mounted) setState(() => _saving = false); }
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 16),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(AppStrings.of(context, 'siteSettingsAdminTitle'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        if (!_loaded) const LinearProgressIndicator(),
        const SizedBox(height: 10),
        _field(_apkCtrl, AppStrings.of(context, 'apkUrlLabel')),
        _field(_playCtrl, AppStrings.of(context, 'playStoreUrlLabel')),
        _field(_ytUrlCtrl, AppStrings.of(context, 'youtubeUrlLabel')),
        _field(_ytTitleCtrl, AppStrings.of(context, 'youtubeTitleLabel')),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(AppStrings.of(context, 'registerOnlyToggle'), style: const TextStyle(fontSize: 13)),
          value: _registerOnly, onChanged: (v) => setState(() => _registerOnly = v),
        ),
        ElevatedButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.save_outlined),
          label: Text(AppStrings.of(context, 'save')),
        ),
      ]),
    ),
  );

  Widget _field(TextEditingController c, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(controller: c, decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true)),
  );
}
