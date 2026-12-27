import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/admin_website_ads_service.dart';
import '../services/cloud_storage_apk_service.dart';
import '../../../core/services/support_contact_service.dart';

/// Admin panel tab to upload, manage, pause, and delete Photo & Video ads for
/// the public website (`kurichya-matrimony.web.app`) and in-app notice banners
/// (kept completely separate from mobile AdMob ads).
class AdminWebsiteAdsTab extends StatefulWidget {
  const AdminWebsiteAdsTab({super.key});

  @override
  State<AdminWebsiteAdsTab> createState() => _AdminWebsiteAdsTabState();
}

class _AdminWebsiteAdsTabState extends State<AdminWebsiteAdsTab>
    with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _mediaUrlController = TextEditingController();
  final _redirectUrlController = TextEditingController();
  final _ctaController = TextEditingController(text: 'കൂടുതൽ അറിയുക');
  final _sponsorController =
      TextEditingController(text: 'PCM WAYANAD / Kurichiyar Matrimony');

  String _mediaType = 'photo'; // 'photo' | 'video'
  ApkUploadBackend _selectedBackend = ApkUploadBackend.auto;
  bool _showOnWebsite = true;
  bool _showInAppNotice = true;
  bool _isLoading = true;
  bool _isUploadingMedia = false;
  bool _isSubmitting = false;
  double _uploadProgress = 0.0;
  Uint8List? _pickedBytes;
  String _pickedFileName = '';
  String _pickedSizeLabel = '';
  String? _busyAdId;
  List<AdminWebsiteAd> _ads = const [];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadAds();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _mediaUrlController.dispose();
    _redirectUrlController.dispose();
    _ctaController.dispose();
    _sponsorController.dispose();
    super.dispose();
  }

  Future<void> _loadAds() async {
    if (mounted) setState(() => _isLoading = true);
    final items = await AdminWebsiteAdsService.instance.loadAds();
    if (!mounted) return;
    setState(() {
      _ads = items;
      _isLoading = false;
    });
  }

  Future<void> _pickAdMedia() async {
    if (_isUploadingMedia || _isSubmitting) return;
    try {
      final isVideo = _mediaType == 'video';
      final allowed = isVideo
          ? const ['mp4', 'webm', 'mov', 'm4v']
          : const ['jpg', 'jpeg', 'png', 'webp'];

      FilePickerResult? picked;
      try {
        picked = await FilePicker.platform.pickFiles(
          type: isVideo ? FileType.video : FileType.image,
          withData: true,
        );
      } catch (_) {
        picked = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: allowed,
          withData: true,
        );
      }
      if (picked == null || picked.files.isEmpty) return;

      final file = picked.files.first;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('തിരഞ്ഞെടുത്ത ഫയൽ വായിക്കാനായില്ല.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (!mounted) return;
      setState(() {
        _pickedBytes = bytes;
        _pickedFileName = file.name;
        _pickedSizeLabel = CloudStorageApkService.formatByteSize(bytes.length);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ഫയൽ തിരഞ്ഞെടുക്കുന്നതിൽ പിശക്: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<bool> _uploadPickedMedia() async {
    final bytes = _pickedBytes;
    if (bytes == null || bytes.isEmpty) return true;
    if (_isUploadingMedia) return false;

    setState(() {
      _isUploadingMedia = true;
      _uploadProgress = 0.0;
    });

    final result = await CloudStorageApkService.uploadAdMediaBytes(
      bytes: bytes,
      fileName: _pickedFileName,
      mediaType: _mediaType,
      backend: _selectedBackend,
      onProgress: (p) {
        if (mounted) setState(() => _uploadProgress = p);
      },
    );

    if (!mounted) return false;
    setState(() {
      _isUploadingMedia = false;
      _uploadProgress = result.hasUrl ? 1.0 : 0.0;
    });

    if (!result.hasUrl) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.warning ?? 'മീഡിയ അപ്‌ലോഡ് ചെയ്യാനായില്ല.'),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return false;
    }

    _mediaUrlController.text = result.downloadUrl;
    setState(() {
      _pickedBytes = null;
      _pickedFileName = '';
      _pickedSizeLabel = '';
    });
    return true;
  }

  Future<void> _publishAd() async {
    if (_isSubmitting || _isUploadingMedia) return;

    if (_pickedBytes != null) {
      final ok = await _uploadPickedMedia();
      if (!ok || !mounted) return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);
    final res = await AdminWebsiteAdsService.instance.publishAd(
      title: _titleController.text,
      description: _descController.text,
      mediaType: _mediaType,
      mediaUrl: _mediaUrlController.text,
      redirectUrl: _redirectUrlController.text,
      ctaText: _ctaController.text,
      sponsorName: _sponsorController.text,
      showOnWebsite: _showOnWebsite,
      showInAppNotice: _showInAppNotice,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res.warnings.isEmpty
              ? res.message
              : '${res.message}\n${res.warnings.join('\n')}',
        ),
        backgroundColor: res.success ? Colors.green.shade700 : Colors.red.shade700,
      ),
    );

    if (res.success) {
      _titleController.clear();
      _descController.clear();
      _mediaUrlController.clear();
      _redirectUrlController.clear();
      await _loadAds();
    }
  }

  Future<void> _confirmAndDeleteAd(AdminWebsiteAd ad) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'പരസ്യം നീക്കം ചെയ്യണോ?',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ad.title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(
              'സ്ഥിരീകരിച്ചാൽ വെബ്സൈറ്റിൽ നിന്നും ആപ്പ് നോട്ടീസിൽ നിന്നും ക്ലൗഡ് സ്റ്റോറേജിൽ നിന്നും ഈ ${ad.isVideo ? "വീഡിയോ" : "ഫോട്ടോ"} നീക്കം ചെയ്യപ്പെടും.',
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('റദ്ദാക്കുക'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            child: const Text('നീക്കം ചെയ്യുക'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyAdId = ad.id);
    final res = await AdminWebsiteAdsService.instance.deleteAd(ad);
    if (!mounted) return;
    setState(() => _busyAdId = null);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? Colors.green.shade700 : Colors.red.shade700,
      ),
    );
    if (res.success) await _loadAds();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      onRefresh: _loadAds,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildUploadFormCard(),
                const SizedBox(height: 16),
                _buildAdsListCard(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUploadFormCard() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'വെബ്സൈറ്റ് ഫോട്ടോ / വീഡിയോ പരസ്യം ചേർക്കുക',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5),
              ),
              const SizedBox(height: 4),
              ListenableBuilder(
                listenable: SupportContactService.instance,
                builder: (context, _) => Text(
                  'മൊബൈൽ AdMob-ൽ നിന്ന് വേറിട്ട് വെബ്സൈറ്റ് സന്ദർശകർക്ക് (${SupportContactService.instance.current.websiteDisplay}) കാണിക്കേണ്ട സ്വന്തം ഫോട്ടോ/വീഡിയോ പരസ്യങ്ങൾ ഇവിടെ അപ്‌ലോഡ് ചെയ്യാം.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    avatar: const Icon(Icons.photo_library_outlined, size: 17),
                    label: const Text('ഫോട്ടോ പരസ്യം (Photo Ad)'),
                    selected: _mediaType == 'photo',
                    onSelected: (_) => setState(() {
                      _mediaType = 'photo';
                      _pickedBytes = null;
                      _pickedFileName = '';
                    }),
                  ),
                  ChoiceChip(
                    avatar: const Icon(Icons.video_library_outlined, size: 17),
                    label: const Text('വീഡിയോ പരസ്യം (Video Ad)'),
                    selected: _mediaType == 'video',
                    onSelected: (_) => setState(() {
                      _mediaType = 'video';
                      _pickedBytes = null;
                      _pickedFileName = '';
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: ApkUploadBackend.values.map((b) {
                  return ChoiceChip(
                    label: Text(b.label, style: const TextStyle(fontSize: 11.5)),
                    selected: _selectedBackend == b,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_isUploadingMedia || _isSubmitting)
                        ? null
                        : (_) => setState(() => _selectedBackend = b),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: (_isUploadingMedia || _isSubmitting)
                        ? null
                        : _pickAdMedia,
                    icon: Icon(
                      _mediaType == 'video'
                          ? Icons.video_file_outlined
                          : Icons.add_photo_alternate_outlined,
                      size: 18,
                    ),
                    label: Text(
                      _pickedFileName.isEmpty
                          ? (_mediaType == 'video'
                              ? 'വീഡിയോ തിരഞ്ഞെടുക്കുക (.mp4/.webm)'
                              : 'ഫോട്ടോ തിരഞ്ഞെടുക്കുക (.jpg/.png)')
                          : 'മാറ്റുക ($_pickedFileName • $_pickedSizeLabel)',
                    ),
                  ),
                  if (_pickedBytes != null)
                    ElevatedButton.icon(
                      onPressed: (_isUploadingMedia || _isSubmitting)
                          ? null
                          : _uploadPickedMedia,
                      icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                      label: Text(
                        _isUploadingMedia
                            ? 'അപ്‌ലോഡ്: ${(_uploadProgress * 100).round()}%'
                            : 'ക്ലൗഡിലേക്ക് അപ്‌ലോഡ് ചെയ്യുക',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F766E),
                        foregroundColor: Colors.white,
                      ),
                    ),
                ],
              ),
              if (_isUploadingMedia) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: _uploadProgress > 0 ? _uploadProgress : null,
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _mediaUrlController,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'ഫോട്ടോ / വീഡിയോ URL (അപ്‌ലോഡ് ചെയ്യുമ്പോൾ സ്വയം നിറയും)',
                  hintText: 'https://...',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                validator: (v) {
                  if (_pickedBytes != null) return null;
                  final clean = v?.trim().toLowerCase() ?? '';
                  if (!clean.startsWith('http://') &&
                      !clean.startsWith('https://')) {
                    return 'http:// അല്ലെങ്കിൽ https:// ലിങ്ക് നൽകുക (അല്ലെങ്കിൽ ഫയൽ തിരഞ്ഞെടുക്കുക)';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'പരസ്യത്തിന്റെ തലക്കെട്ട് (Title)',
                  hintText: 'ഉദാ: PCM WAYANAD — പ്രീമിയം സീലിംഗ് വർക്കുകൾ',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'തലക്കെട്ട് ആവശ്യമാണ്';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'വിവരണം (Optional)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final redirectField = TextFormField(
                    controller: _redirectUrlController,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'ക്ലിക്ക് ചെയ്യുമ്പോൾ തുറക്കേണ്ട ലിങ്ക് (Optional)',
                      hintText: 'https://wa.me/91...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  );
                  final ctaField = TextFormField(
                    controller: _ctaController,
                    decoration: const InputDecoration(
                      labelText: 'ബട്ടൺ പേര് (CTA Label)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  );
                  if (constraints.maxWidth >= 460) {
                    return Row(
                      children: [
                        Expanded(child: redirectField),
                        const SizedBox(width: 12),
                        Expanded(child: ctaField),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      redirectField,
                      const SizedBox(height: 12),
                      ctaField,
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _sponsorController,
                decoration: const InputDecoration(
                  labelText: 'സ്പോൺസർ / വിഭാഗം നാമം',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  FilterChip(
                    label: const Text('വെബ്സൈറ്റിൽ കാണിക്കുക'),
                    selected: _showOnWebsite,
                    onSelected: (v) => setState(() => _showOnWebsite = v),
                  ),
                  FilterChip(
                    label: const Text('ആപ്പ് നോട്ടീസ് ബോർഡിൽ കാണിക്കുക'),
                    selected: _showInAppNotice,
                    onSelected: (v) => setState(() => _showInAppNotice = v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _publishAd,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.campaign_rounded),
                label: Text(
                  _isSubmitting
                      ? 'പ്രസിദ്ധീകരിക്കുന്നു...'
                      : 'പരസ്യം വെബ്സൈറ്റിൽ പ്രസിദ്ധീകരിക്കുക',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF000080),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAdsListCard() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'പ്രസിദ്ധീകരിച്ച പരസ്യങ്ങൾ (${_ads.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15.5,
                  ),
                ),
                IconButton(
                  tooltip: 'പുതുക്കുക',
                  onPressed: _isLoading ? null : _loadAds,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_isLoading)
              const LinearProgressIndicator()
            else if (_ads.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'നിലവിൽ അപ്‌ലോഡ് ചെയ്ത വെബ്സൈറ്റ് ഫോട്ടോ/വീഡിയോ പരസ്യങ്ങൾ ഒന്നുമില്ല.',
                  style: TextStyle(color: Colors.black54, fontSize: 13),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _ads.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, index) => _buildAdTile(_ads[index]),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdTile(AdminWebsiteAd ad) {
    final isBusy = _busyAdId == ad.id;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ad.isActive ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: ad.isActive ? Colors.green.shade300 : Colors.grey.shade300,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                ad.isVideo ? Icons.videocam_rounded : Icons.image_rounded,
                size: 18,
                color: const Color(0xFF000080),
              ),
              Text(
                ad.title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              Chip(
                label: Text(
                  ad.isVideo ? 'VIDEO AD' : 'PHOTO AD',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              Chip(
                label: Text(
                  ad.isActive ? 'LIVE' : 'PAUSED',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: ad.isActive
                        ? Colors.green.shade800
                        : Colors.grey.shade700,
                  ),
                ),
                backgroundColor:
                    ad.isActive ? Colors.green.shade100 : Colors.grey.shade200,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
          if (!ad.isVideo && ad.mediaUrl.isNotEmpty) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 160),
                child: Image.network(
                  ad.mediaUrl,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 60,
                    color: Colors.grey.shade200,
                    alignment: Alignment.center,
                    child: const Text('ചിത്രം പ്രിവ്യൂ ലഭ്യമല്ല'),
                  ),
                ),
              ),
            ),
          ],
          if (ad.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(ad.description, style: const TextStyle(fontSize: 12.5)),
          ],
          const SizedBox(height: 6),
          Text(
            ad.mediaUrl,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: Colors.blue.shade900),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: isBusy
                    ? null
                    : () async {
                        setState(() => _busyAdId = ad.id);
                        await AdminWebsiteAdsService.instance
                            .toggleAdActive(ad, !ad.isActive);
                        if (!mounted) return;
                        setState(() => _busyAdId = null);
                        await _loadAds();
                      },
                icon: Icon(
                  ad.isActive ? Icons.pause_circle_outline : Icons.play_circle_outline,
                  size: 16,
                ),
                label: Text(ad.isActive ? 'താൽക്കാലികമായി നിർത്തുക' : 'സജീവമാക്കുക'),
              ),
              OutlinedButton.icon(
                onPressed: isBusy ? null : () => _confirmAndDeleteAd(ad),
                icon: isBusy
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_outline, size: 16),
                label: const Text('നീക്കം ചെയ്യുക'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade300),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
