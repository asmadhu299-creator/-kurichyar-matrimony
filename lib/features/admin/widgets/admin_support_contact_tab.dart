import 'package:flutter/material.dart';
import '../../../core/config/admin_config.dart';
import '../../../core/services/support_contact_service.dart';
import '../../../core/utils/youtube_url_helper.dart';

/// Editable Admin section for Support Phone Number, Support Email, and Official Website.
/// Saves to `app_config/support_info` (and syncs `app_settings/footer_config` and
/// `app_configs/global`) so changes propagate dynamically across app and site.
class AdminSupportContactTab extends StatefulWidget {
  const AdminSupportContactTab({super.key});

  @override
  State<AdminSupportContactTab> createState() => _AdminSupportContactTabState();
}

class _AdminSupportContactTabState extends State<AdminSupportContactTab>
    with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _websiteController = TextEditingController();
  final _youtubeController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _syncControllers(SupportContactService.instance.current);
    _loadLatest();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _emailController.dispose();
    _websiteController.dispose();
    _youtubeController.dispose();
    super.dispose();
  }

  void _syncControllers(SupportContactInfo info) {
    _phoneController.text = info.phone;
    _emailController.text = info.email;
    _websiteController.text = info.websiteDisplay;
    _youtubeController.text = info.waitingYoutubeUrl;
  }

  Future<void> _loadLatest() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      final info = await SupportContactService.instance.fetchLatest();
      if (!mounted) return;
      _syncControllers(info);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveSettings() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    try {
      final saved = await SupportContactService.instance.saveSettings(
        phone: _phoneController.text,
        email: _emailController.text,
        website: _websiteController.text,
        waitingYoutubeUrl: _youtubeController.text,
      );
      if (!mounted) return;
      _syncControllers(saved);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'സപ്പോർട്ട് & കോൺടാക്റ്റ് വിവരങ്ങൾ സേവ് ചെയ്തു! ആപ്പിലും വെബ്സൈറ്റിലും ഉടൻ അപ്‌ഡേറ്റ് ആകും.',
          ),
          backgroundColor: Color(0xFF166534),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('സേവ് ചെയ്യുന്നതിൽ പിശക്: $e'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _restoreDefaultsToForm() {
    _syncControllers(SupportContactInfo.defaults);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'ഡിഫോൾട്ട് വിവരങ്ങൾ നിറച്ചു. മാറ്റങ്ങൾ ഉറപ്പിക്കാൻ "സേവ് ചെയ്യുക" അമർത്തുക.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String? _validatePhone(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'സപ്പോർട്ട് ഫോൺ നമ്പർ നൽകുക';
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10 || digits.length > 15) {
      return 'സാധുവായ ഫോൺ നമ്പർ നൽകുക (ഉദാ: ${AdminConfig.formattedAdminPhone})';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final trimmed = SupportContactInfo.normalizeEmail(value);
    if ((value ?? '').trim().isEmpty) return 'സപ്പോർട്ട് ഇമെയിൽ നൽകുക';
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailRegex.hasMatch(trimmed)) {
      return 'സാധുവായ ഇമെയിൽ നൽകുക (ഉദാ: ${AdminConfig.supportEmail})';
    }
    return null;
  }

  String? _validateWebsite(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) return 'ഔദ്യോഗിക വെബ്സൈറ്റ് വിലാസം നൽകുക';
    final clean = SupportContactInfo.normalizeWebsiteDisplay(raw);
    if (clean.contains(' ') || !clean.contains('.')) {
      return 'സാധുവായ വെബ്സൈറ്റ് നൽകുക (ഉദാ: ${AdminConfig.websiteDomain})';
    }
    return null;
  }

  String? _validateYoutubeUrl(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) return null;
    if (!YouTubeUrlHelper.isValidYoutubeUrl(raw)) {
      return 'സാധുവായ YouTube watch/shorts/youtu.be ലിങ്ക് നൽകുക';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      onRefresh: _loadLatest,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildLivePreviewCard(),
                const SizedBox(height: 14),
                _buildEditFormCard(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLivePreviewCard() {
    return ListenableBuilder(
      listenable: SupportContactService.instance,
      builder: (context, _) {
        final active = SupportContactService.instance.current;
        return Card(
          elevation: 1.5,
          color: const Color(0xFFF8FAFC),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: Colors.indigo.shade100),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF000080).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.contact_support_rounded,
                        color: Color(0xFF000080),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Support & Contact Settings',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15.5,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'നിലവിൽ ആപ്പിലും വെബ്സൈറ്റിലും കാണിക്കുന്ന വിവരങ്ങൾ',
                            style: TextStyle(fontSize: 12, color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'പുതുക്കുക',
                      onPressed: _isLoading ? null : _loadLatest,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                if (_isLoading) ...[
                  const SizedBox(height: 10),
                  const LinearProgressIndicator(),
                ],
                const SizedBox(height: 12),
                _buildPreviewRow(Icons.phone_outlined, 'ഫോൺ', active.phone),
                const SizedBox(height: 6),
                _buildPreviewRow(Icons.email_outlined, 'ഇമെയിൽ', active.email),
                const SizedBox(height: 6),
                _buildPreviewRow(Icons.language_rounded, 'വെബ്സൈറ്റ്', active.websiteDisplay),
                const SizedBox(height: 6),
                _buildPreviewRow(
                  Icons.ondemand_video_rounded,
                  'വെയിറ്റിംഗ് യൂട്യൂബ്',
                  active.waitingYoutubeUrl.isNotEmpty
                      ? active.waitingYoutubeUrl
                      : 'സെറ്റ് ചെയ്തിട്ടില്ല (Hidden)',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPreviewRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF000080)),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: Color(0xFF334155),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: Color(0xFF0F172A),
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 2,
          ),
        ),
      ],
    );
  }

  Widget _buildEditFormCard() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'സപ്പോർട്ട് & കോൺടാക്റ്റ് വിവരങ്ങൾ എഡിറ്റ് ചെയ്യുക',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5),
              ),
              const SizedBox(height: 4),
              Text(
                'ഇവിടെ വരുത്തുന്ന മാറ്റങ്ങൾ ഹെൽപ്പ് ഷീറ്റുകൾ, സപ്പോർട്ട് സ്ക്രീനുകൾ, ഫൂട്ടർ, വെബ്സൈറ്റ് കോൺടാക്റ്റ് ഭാഗങ്ങൾ എന്നിവയിൽ സ്വയം അപ്‌ഡേറ്റ് ആകും.',
                style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700, height: 1.4),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Support Phone Number (സപ്പോർട്ട് ഫോൺ നമ്പർ)',
                  hintText: AdminConfig.formattedAdminPhone,
                  prefixIcon: Icon(Icons.phone_in_talk_outlined),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                validator: _validatePhone,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Support Email (സപ്പോർട്ട് ഇമെയിൽ)',
                  hintText: AdminConfig.supportEmail,
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                validator: _validateEmail,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _websiteController,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Official Website (ഔദ്യോഗിക വെബ്സൈറ്റ്)',
                  hintText: AdminConfig.websiteDomain,
                  prefixIcon: Icon(Icons.language_rounded),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                validator: _validateWebsite,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _youtubeController,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: 'Waiting Screen YouTube Video URL (Optional)',
                  hintText: 'https://www.youtube.com/watch?v=... or /shorts/...',
                  helperText: 'വെയിറ്റിംഗ് സ്ക്രീനിൽ വീഡിയോ കാണിക്കാൻ ലിങ്ക് ചേർക്കുക; ഒഴിച്ചിട്ടാൽ മറച്ചിരിക്കും.',
                  helperMaxLines: 2,
                  prefixIcon: const Icon(Icons.ondemand_video_rounded),
                  suffixIcon: IconButton(
                    tooltip: 'Clear YouTube Link',
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () => _youtubeController.clear(),
                  ),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                validator: _validateYoutubeUrl,
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isSaving ? null : _restoreDefaultsToForm,
                    icon: const Icon(Icons.restore_rounded, size: 18),
                    label: const Text('ഡിഫോൾട്ട് വിലാസങ്ങൾ (Defaults)'),
                  ),
                  ElevatedButton.icon(
                    onPressed: _isSaving ? null : _saveSettings,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_rounded, size: 18),
                    label: Text(_isSaving ? 'സേവ് ചെയ്യുന്നു...' : 'സേവ് ചെയ്യുക (Save)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF000080),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
