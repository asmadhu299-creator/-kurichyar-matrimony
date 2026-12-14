import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/admin_app_update_service.dart';
import '../services/cloud_storage_apk_service.dart';
import '../../../core/services/support_contact_service.dart';

/// Admin panel tab for publishing new app updates and safely deleting
/// old or broken update entries with confirmation dialogs.
class AdminAppUpdateTab extends StatefulWidget {
  const AdminAppUpdateTab({super.key});

  @override
  State<AdminAppUpdateTab> createState() => _AdminAppUpdateTabState();
}

class _AdminAppUpdateTabState extends State<AdminAppUpdateTab>
    with AutomaticKeepAliveClientMixin {
  static const String _kSavedVersionName = 'admin_update_saved_version_name';
  static const String _kSavedVersionCode = 'admin_update_saved_version_code';
  static const String _kSavedApkUrl = 'admin_update_saved_apk_url';
  static const String _kSavedFileName = 'admin_update_saved_file_name';
  static const String _kSavedFileSize = 'admin_update_saved_file_size';
  static const String _kSavedReleaseNotes = 'admin_update_saved_release_notes';
  static const String _kSavedForceUpdate = 'admin_update_saved_force_update';

  final _formKey = GlobalKey<FormState>();
  final _versionNameController = TextEditingController();
  final _versionCodeController = TextEditingController();
  final _apkUrlController = TextEditingController();
  final _fileNameController = TextEditingController();
  final _fileSizeController = TextEditingController();
  final _releaseNotesController = TextEditingController();

  SharedPreferences? _prefs;
  bool _isRestoringDraft = false;
  bool _forceUpdate = false;
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isUploadingApk = false;
  double _uploadProgress = 0.0;
  ApkUploadBackend _selectedBackend = ApkUploadBackend.auto;
  Uint8List? _selectedApkBytes;
  String _selectedApkName = '';
  String _selectedApkSizeLabel = '';
  String? _busyReleaseId;

  String _installedVersion = '1.0.3';
  int _installedBuild = 5;
  AdminUpdateOverview _overview = const AdminUpdateOverview();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _versionNameController.addListener(_onDraftChanged);
    _versionCodeController.addListener(_onDraftChanged);
    _apkUrlController.addListener(_onDraftChanged);
    _fileNameController.addListener(_onDraftChanged);
    _fileSizeController.addListener(_onDraftChanged);
    _releaseNotesController.addListener(_onDraftChanged);
    _initData();
  }

  @override
  void dispose() {
    _versionNameController.removeListener(_onDraftChanged);
    _versionCodeController.removeListener(_onDraftChanged);
    _apkUrlController.removeListener(_onDraftChanged);
    _fileNameController.removeListener(_onDraftChanged);
    _fileSizeController.removeListener(_onDraftChanged);
    _releaseNotesController.removeListener(_onDraftChanged);
    _versionNameController.dispose();
    _versionCodeController.dispose();
    _apkUrlController.dispose();
    _fileNameController.dispose();
    _fileSizeController.dispose();
    _releaseNotesController.dispose();
    super.dispose();
  }

  void _onDraftChanged() {
    if (_isRestoringDraft) return;
    _persistFormDraft();
  }

  Future<void> _persistFormDraft() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs ??= prefs;
      await prefs.setString(_kSavedVersionName, _versionNameController.text.trim());
      await prefs.setString(_kSavedVersionCode, _versionCodeController.text.trim());
      await prefs.setString(_kSavedApkUrl, _apkUrlController.text.trim());
      await prefs.setString(_kSavedFileName, _fileNameController.text.trim());
      await prefs.setString(_kSavedFileSize, _fileSizeController.text.trim());
      await prefs.setString(_kSavedReleaseNotes, _releaseNotesController.text);
      await prefs.setBool(_kSavedForceUpdate, _forceUpdate);
    } catch (_) {}
  }

  Future<void> _restoreSavedDraft() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs ??= prefs;
      final savedName = prefs.getString(_kSavedVersionName) ?? '';
      final savedCode = prefs.getString(_kSavedVersionCode) ?? '';
      final savedUrl = prefs.getString(_kSavedApkUrl) ?? '';
      final savedFileName = prefs.getString(_kSavedFileName) ?? '';
      final savedSize = prefs.getString(_kSavedFileSize) ?? '';
      final savedNotes = prefs.getString(_kSavedReleaseNotes) ?? '';
      final savedForce = prefs.getBool(_kSavedForceUpdate) ?? false;

      _isRestoringDraft = true;
      if (savedName.isNotEmpty && _versionNameController.text.trim().isEmpty) {
        _versionNameController.text = savedName;
      }
      if (savedCode.isNotEmpty && _versionCodeController.text.trim().isEmpty) {
        _versionCodeController.text = savedCode;
      }
      if (savedUrl.isNotEmpty && _apkUrlController.text.trim().isEmpty) {
        _apkUrlController.text = savedUrl;
      }
      if (savedFileName.isNotEmpty && _fileNameController.text.trim().isEmpty) {
        _fileNameController.text = savedFileName;
      }
      if (savedSize.isNotEmpty && _fileSizeController.text.trim().isEmpty) {
        _fileSizeController.text = savedSize;
      }
      if (savedNotes.isNotEmpty && _releaseNotesController.text.trim().isEmpty) {
        _releaseNotesController.text = savedNotes;
      }
      _isRestoringDraft = false;
      if (mounted && savedForce != _forceUpdate) {
        setState(() => _forceUpdate = savedForce);
      }
    } catch (_) {
      _isRestoringDraft = false;
    }
  }

  Future<void> _initData() async {
    await _restoreSavedDraft();
    try {
      final info = await PackageInfo.fromPlatform();
      _installedVersion = info.version;
      _installedBuild = int.tryParse(info.buildNumber) ?? 1;
    } catch (_) {}

    await _loadOverview();
    if (!mounted) return;

    // Preserve any user-entered or restored Version Name & Build Code;
    // only recover from Firestore or fill initial suggestion if still empty.
    _isRestoringDraft = true;
    if (_versionNameController.text.trim().isEmpty &&
        _overview.lastEnteredVersionName.isNotEmpty) {
      _versionNameController.text = _overview.lastEnteredVersionName;
    }
    if (_versionCodeController.text.trim().isEmpty &&
        _overview.lastEnteredVersionCode > 0) {
      _versionCodeController.text = '${_overview.lastEnteredVersionCode}';
    }
    if (_apkUrlController.text.trim().isEmpty &&
        _overview.activeLiveRelease?.apkUrl.isNotEmpty == true) {
      _apkUrlController.text = _overview.activeLiveRelease!.apkUrl;
    }
    _isRestoringDraft = false;

    if (_versionNameController.text.trim().isEmpty &&
        _versionCodeController.text.trim().isEmpty) {
      _prefillNextBuildSuggestion();
    } else {
      await _persistFormDraft();
    }
  }

  Future<void> _loadOverview() async {
    if (mounted) setState(() => _isLoading = true);
    final result = await AdminAppUpdateService.instance.loadOverview();
    if (!mounted) return;
    setState(() {
      _overview = result;
      _isLoading = false;
    });
  }

  void _prefillNextBuildSuggestion() {
    final currentEnteredCode = int.tryParse(_versionCodeController.text.trim()) ?? 0;
    final liveCode = _overview.activeLiveRelease?.versionCode ?? 0;
    final savedRemoteCode = _overview.lastEnteredVersionCode;

    int baseCode = _installedBuild;
    if (liveCode > baseCode) baseCode = liveCode;
    if (savedRemoteCode > baseCode) baseCode = savedRemoteCode;
    if (currentEnteredCode > baseCode) baseCode = currentEnteredCode;

    final seedVersion = _versionNameController.text.trim().isNotEmpty
        ? _versionNameController.text.trim()
        : (_overview.lastEnteredVersionName.isNotEmpty
            ? _overview.lastEnteredVersionName
            : _installedVersion);

    final parts = seedVersion.split('+').first.split('.');
    String suggestedName = seedVersion;
    if (parts.length == 3) {
      final patch = int.tryParse(parts[2]) ?? 0;
      suggestedName = '${parts[0]}.${parts[1]}.${patch + 1}';
    }

    _isRestoringDraft = true;
    _versionNameController.text = suggestedName;
    _versionCodeController.text = '${baseCode + 1}';
    if (_apkUrlController.text.trim().isEmpty) {
      _apkUrlController.text =
          _overview.activeLiveRelease?.apkUrl.isNotEmpty == true
              ? _overview.activeLiveRelease!.apkUrl
              : SupportContactService.instance.current.buildUrl(
                  '/download/app.apk',
                );
    }
    _isRestoringDraft = false;
    _persistFormDraft();
    if (mounted) setState(() {});
  }

  Future<void> _pickApkFile() async {
    if (_isUploadingApk || _isSubmitting) return;
    try {
      FilePickerResult? picked;
      try {
        picked = await FilePicker.platform.pickFiles(
          type: kIsWeb ? FileType.custom : FileType.any,
          allowedExtensions: kIsWeb ? const ['apk'] : null,
          withData: true,
        );
      } catch (_) {
        picked = await FilePicker.platform.pickFiles(
          type: FileType.any,
          withData: true,
        );
      }

      if (picked == null || picked.files.isEmpty) return;
      final file = picked.files.first;
      if (!file.name.toLowerCase().endsWith('.apk')) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ദയവായി ഒരു .apk ഫയൽ മാത്രം തിരഞ്ഞെടുക്കുക.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('തിരഞ്ഞെടുത്ത APK ഫയൽ വായിക്കാനായില്ല (withData).'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final formatted = CloudStorageApkService.formatByteSize(bytes.length);
      _isRestoringDraft = true;
      _fileNameController.text = file.name;
      _fileSizeController.text = formatted;
      _isRestoringDraft = false;
      await _persistFormDraft();

      if (!mounted) return;
      setState(() {
        _selectedApkBytes = bytes;
        _selectedApkName = file.name;
        _selectedApkSizeLabel = formatted;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('APK ഫയൽ തിരഞ്ഞെടുക്കുന്നതിൽ പിശക്: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<bool> _uploadSelectedApk() async {
    final bytes = _selectedApkBytes;
    if (bytes == null || bytes.isEmpty) return true;
    if (_isUploadingApk) return false;

    setState(() {
      _isUploadingApk = true;
      _uploadProgress = 0.0;
    });

    final result = await CloudStorageApkService.uploadApkBytes(
      bytes: bytes,
      fileName: _selectedApkName,
      backend: _selectedBackend,
      onProgress: (p) {
        if (mounted) {
          setState(() => _uploadProgress = p);
        }
      },
    );

    if (!mounted) return false;
    setState(() {
      _isUploadingApk = false;
      _uploadProgress = result.hasUrl ? 1.0 : 0.0;
    });

    if (!result.hasUrl) {
      _showResultFeedback(
        AdminUpdateActionResult(
          success: false,
          message: 'APK അപ്‌ലോഡ് പൂർത്തിയാക്കാനായില്ല.',
          warnings: [if (result.warning != null) result.warning!],
        ),
      );
      return false;
    }

    _isRestoringDraft = true;
    _apkUrlController.text = result.downloadUrl;
    _fileNameController.text = result.fileName;
    if (result.formattedSize.isNotEmpty) {
      _fileSizeController.text = result.formattedSize;
    }
    _isRestoringDraft = false;
    await _persistFormDraft();

    if (mounted) {
      setState(() {
        _selectedApkBytes = null;
        _selectedApkName = '';
        _selectedApkSizeLabel = '';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'APK അപ്‌ലോഡ് ചെയ്തു (${result.fileName} • ${result.formattedSize}). ഇനി "അപ്‌ഡേറ്റ് പ്രസിദ്ധീകരിക്കുക" അമർത്തുക.',
          ),
          backgroundColor: Colors.green.shade700,
        ),
      );
    }
    return true;
  }

  Future<void> _handlePublish() async {
    if (_isSubmitting || _isUploadingApk) return;

    if (_selectedApkBytes != null) {
      final uploaded = await _uploadSelectedApk();
      if (!uploaded || !mounted) return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;

    final parsedCode = int.tryParse(_versionCodeController.text.trim()) ?? 0;
    await _persistFormDraft();
    setState(() => _isSubmitting = true);

    final result = await AdminAppUpdateService.instance.publishUpdate(
      versionName: _versionNameController.text,
      versionCode: parsedCode,
      apkUrl: _apkUrlController.text,
      releaseNotes: _releaseNotesController.text,
      fileSize: _fileSizeController.text,
      fileName: _fileNameController.text,
      forceUpdate: _forceUpdate,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    _showResultFeedback(result);

    if (result.success) {
      // Preserve entered Version Name & Version Code across publish & reloads
      await _persistFormDraft();
      await _loadOverview();
    }
  }

  Future<void> _confirmAndActivateRelease(AdminReleaseRecord item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'ഈ അപ്‌ഡേറ്റ് ലൈവ് ആക്കണോ?',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'പതിപ്പ്: v${item.versionName} (Build ${item.versionCode})',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'ലിങ്ക്: ${item.apkUrl}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 10),
            const Text(
              'സ്ഥിരീകരിച്ചാൽ ഉപയോക്താക്കൾക്ക് ഈ പതിപ്പിലേക്കുള്ള അപ്‌ഡേറ്റ് ലഭിച്ചുതുടങ്ങും.',
              style: TextStyle(fontSize: 13),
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
              backgroundColor: const Color(0xFF000080),
              foregroundColor: Colors.white,
            ),
            child: const Text('ലൈവ് ആക്കുക'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyReleaseId = item.id);
    final result = await AdminAppUpdateService.instance.publishUpdate(
      versionName: item.versionName,
      versionCode: item.versionCode,
      apkUrl: item.apkUrl,
      releaseNotes: item.releaseNotes,
      fileSize: item.fileSize,
      forceUpdate: item.forceUpdate,
    );
    if (!mounted) return;
    setState(() => _busyReleaseId = null);
    _showResultFeedback(result);
    if (result.success) await _loadOverview();
  }

  Future<void> _confirmAndDeleteRelease(AdminReleaseRecord item) async {
    final provider = CloudStorageApkService.detectProvider(item.apkUrl);
    final storageLabel = provider == ApkStorageProvider.firebaseStorage
        ? 'Firebase Storage APK'
        : provider == ApkStorageProvider.supabaseStorage
            ? 'Supabase Storage APK'
            : 'APK / Release Record';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red.shade700),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'അപ്‌ഡേറ്റ് & APK നീക്കം ചെയ്യണോ?',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'പതിപ്പ്: v${item.versionName} (Build ${item.versionCode})',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 4),
            Text(
              'ഉറവിടം: ${item.source} • $storageLabel',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            if (item.apkUrl.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                item.apkUrl,
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Text(
                item.isActiveLive
                    ? 'ഇത് നിലവിൽ ഉപയോക്താക്കൾക്ക് ലഭിക്കുന്ന ലൈവ് അപ്‌ഡേറ്റ് ആണ്. നീക്കം ചെയ്താൽ ഈ അപ്‌ഡേറ്റ് രേഖയും ക്ലൗഡ് സ്റ്റോറേജിലെ ($storageLabel) ഫയലും സ്ഥിരമായി മായ്ക്കപ്പെടും; ഉപയോക്താക്കൾക്ക് ഇനി ലഭിക്കില്ല.'
                    : 'നീക്കം ചെയ്താൽ ഈ അപ്‌ഡേറ്റ് രേഖയും ക്ലൗഡ് സ്റ്റോറേജിലെ ($storageLabel) ഫയലും സ്ഥിരമായി മായ്ക്കും.',
                style: TextStyle(fontSize: 12.5, color: Colors.red.shade900),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('റദ്ദാക്കുക'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.delete_forever, size: 18),
            label: const Text('സ്ഥിരമായി നീക്കം ചെയ്യുക'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyReleaseId = item.id);
    final result = await AdminAppUpdateService.instance.deleteRelease(item);
    if (!mounted) return;
    setState(() => _busyReleaseId = null);
    _showResultFeedback(result);
    if (result.success) await _loadOverview();
  }

  Future<void> _confirmClearAllActive() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'എല്ലാ ലൈവ് അപ്‌ഡേറ്റുകളും നിർത്തണോ?',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        content: const Text(
          'ഇത് app_config/version_control, version_info, app_updates/latest എന്നിവയിലെ നിലവിലെ അപ്‌ഡേറ്റ് നിർദ്ദേശം നീക്കം ചെയ്യുകയും ഉപയോക്താക്കൾക്ക് അപ്‌ഡേറ്റ് പോപ്പ്-അപ്പ് വരുന്നത് ഉടൻ നിർത്തുകയും ചെയ്യും.',
          style: TextStyle(fontSize: 13),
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
            child: const Text('എല്ലാം നീക്കം ചെയ്യുക'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyReleaseId = '__clear_all__');
    final result = await AdminAppUpdateService.instance.clearAllActiveUpdates();
    if (!mounted) return;
    setState(() => _busyReleaseId = null);
    _showResultFeedback(result);
    if (result.success) await _loadOverview();
  }

  void _showResultFeedback(AdminUpdateActionResult result) {
    final text = result.warnings.isEmpty
        ? result.message
        : '${result.message}\n${result.warnings.join(' ')}';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: result.success
            ? (result.warnings.isEmpty ? Colors.green.shade800 : Colors.orange.shade800)
            : Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return RefreshIndicator(
      onRefresh: _loadOverview,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildCurrentStatusCard(),
                const SizedBox(height: 16),
                _buildPublishFormCard(),
                const SizedBox(height: 16),
                _buildReleasesListCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentStatusCard() {
    final live = _overview.activeLiveRelease;
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: live != null ? Colors.amber.shade400 : Colors.grey.shade300,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: live != null
                          ? Colors.amber.shade100
                          : Colors.blueGrey.shade50,
                      child: Icon(
                        Icons.system_update_rounded,
                        color: live != null
                            ? Colors.amber.shade900
                            : Colors.blueGrey.shade700,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Flexible(
                      child: Text(
                        'നിലവിലെ ലൈവ് അപ്‌ഡേറ്റ്',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.5,
                        ),
                      ),
                    ),
                  ],
                ),
                Chip(
                  label: Text(
                    'ആപ്പ്: v$_installedVersion ($_installedBuild)',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                  backgroundColor: Colors.blue.shade50,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_isLoading)
              const LinearProgressIndicator()
            else if (live == null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: const Text(
                  'നിലവിൽ സജീവമായ അപ്‌ഡേറ്റുകൾ ഒന്നുമില്ല (No active update being served).',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
              )
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _buildBadge(
                    'LIVE: v${live.versionName} (Build ${live.versionCode})',
                    Colors.green.shade800,
                    Colors.green.shade50,
                  ),
                  if (live.forceUpdate)
                    _buildBadge(
                      'FORCE UPDATE',
                      Colors.red.shade800,
                      Colors.red.shade50,
                    ),
                  if (live.fileSize.isNotEmpty)
                    _buildBadge(
                      live.fileSize,
                      Colors.blueGrey.shade800,
                      Colors.blueGrey.shade50,
                    ),
                  if (live.apkUrl.isNotEmpty)
                    _buildBadge(
                      switch (CloudStorageApkService.detectProvider(live.apkUrl)) {
                        ApkStorageProvider.firebaseStorage => 'Firebase Storage',
                        ApkStorageProvider.supabaseStorage => 'Supabase Storage',
                        ApkStorageProvider.external => 'External URL',
                        ApkStorageProvider.none => '',
                      },
                      Colors.teal.shade800,
                      Colors.teal.shade50,
                    ),
                ],
              ),
              if (live.fileName.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'APK ഫയൽ: ${live.fileName}',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ],
              if (live.createdAtIso.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'അപ്‌ലോഡ് തീയതി: ${live.createdAtIso.length >= 16 ? live.createdAtIso.substring(0, 16).replaceFirst('T', ' ') : live.createdAtIso}',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                ),
              ],
              if (_overview.detectedActiveSources.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'സജീവ ഡോക്യുമെന്റുകൾ: ${_overview.detectedActiveSources.join(', ')}',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                ),
              ],
              if (live.apkUrl.isNotEmpty) ...[
                const SizedBox(height: 6),
                SelectableText(
                  live.apkUrl,
                  style: TextStyle(fontSize: 12, color: Colors.blue.shade900),
                ),
              ],
              if (live.releaseNotes.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  live.releaseNotes,
                  style: const TextStyle(fontSize: 12.5, color: Colors.black87),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busyReleaseId != null
                        ? null
                        : () => _confirmAndDeleteRelease(live),
                    icon: const Icon(Icons.delete_forever_outlined, size: 18),
                    label: const Text('പഴയ APK നീക്കം ചെയ്യുക (Delete APK)'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade300),
                    ),
                  ),
                  if (_overview.detectedActiveSources.length > 1)
                    TextButton.icon(
                      onPressed: _busyReleaseId != null
                          ? null
                          : _confirmClearAllActive,
                      icon: const Icon(Icons.layers_clear_outlined, size: 18),
                      label: const Text('എല്ലാ സ്ലോട്ടുകളും ക്ലിയർ ചെയ്യുക'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red.shade800,
                      ),
                    ),
                ],
              ),
            ],
            if (_overview.statusWarning != null) ...[
              const SizedBox(height: 8),
              Text(
                _overview.statusWarning!,
                style: TextStyle(fontSize: 12, color: Colors.orange.shade900),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPublishFormCard() {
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
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'പുതിയ അപ്‌ഡേറ്റ് പ്രസിദ്ധീകരിക്കുക',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5),
                  ),
                  TextButton.icon(
                    onPressed: _prefillNextBuildSuggestion,
                    icon: const Icon(Icons.auto_fix_high, size: 16),
                    label: const Text('അടുത്ത ബിൽഡ് (+1) നിറയ്ക്കുക'),
                  ),
                ],
              ),
              if (_overview.lastEnteredVersionName.isNotEmpty ||
                  _overview.lastEnteredVersionCode > 0) ...[
                const SizedBox(height: 4),
                Text(
                  'സംരക്ഷിച്ച വേർഷൻ വിവരം റീലോഡ് ചെയ്താലും നഷ്ടപ്പെടില്ല'
                  ' (Last saved: ${_overview.lastEnteredVersionName.isNotEmpty ? 'v${_overview.lastEnteredVersionName}' : '-'}'
                  '${_overview.lastEnteredVersionCode > 0 ? ' • Build ${_overview.lastEnteredVersionCode}' : ''})',
                  style: TextStyle(fontSize: 11.5, color: Colors.indigo.shade700),
                ),
              ],
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: const Text(
                  'പുതിയ അപ്‌ഡേറ്റ് പ്രസിദ്ധീകരിക്കുമ്പോൾ പഴയ APK ഫയൽ ക്ലൗഡ് സ്റ്റോറേജിൽ നിന്നും പഴയ അപ്‌ഡേറ്റ് രേഖകൾ ഡാറ്റാബേസിൽ നിന്നും സ്വയം നീക്കം ചെയ്യപ്പെടും.',
                  style: TextStyle(fontSize: 11.5, color: Colors.black87),
                ),
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final versionField = TextFormField(
                    controller: _versionNameController,
                    decoration: const InputDecoration(
                      labelText: 'വേർഷൻ നമ്പർ (Version Name)',
                      hintText: 'ഉദാ: 1.0.4',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'വേർഷൻ നമ്പർ ആവശ്യമാണ്';
                      }
                      return null;
                    },
                  );
                  final buildField = TextFormField(
                    controller: _versionCodeController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'ബിൽഡ് കോഡ് (Version Code)',
                      hintText: 'ഉദാ: 6',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    validator: (v) {
                      final parsed = int.tryParse(v?.trim() ?? '');
                      if (parsed == null || parsed <= 0) {
                        return 'ശരിയായ ബിൽഡ് നമ്പർ നൽകുക';
                      }
                      return null;
                    },
                  );

                  if (constraints.maxWidth >= 460) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: versionField),
                        const SizedBox(width: 12),
                        Expanded(child: buildField),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      versionField,
                      const SizedBox(height: 12),
                      buildField,
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              _buildApkFileUploadBox(),
              const SizedBox(height: 12),
              TextFormField(
                controller: _apkUrlController,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'APK ഡൗൺലോഡ് ലിങ്ക് (APK URL)',
                  hintText: 'അപ്‌ലോഡ് ചെയ്യുമ്പോൾ സ്വയം നിറയും അല്ലെങ്കിൽ https://... നൽകുക',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                validator: (v) {
                  if (_selectedApkBytes != null) return null;
                  final clean = v?.trim().toLowerCase() ?? '';
                  if (!clean.startsWith('http://') &&
                      !clean.startsWith('https://')) {
                    return 'http:// അല്ലെങ്കിൽ https:// ലിങ്ക് നൽകുക (അല്ലെങ്കിൽ .apk തിരഞ്ഞെടുക്കുക)';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final fileNameField = TextFormField(
                    controller: _fileNameController,
                    decoration: const InputDecoration(
                      labelText: 'APK ഫയൽ നാമം (Optional)',
                      hintText: 'kurichiyar_v1.0.4.apk',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  );
                  final fileSizeField = TextFormField(
                    controller: _fileSizeController,
                    decoration: const InputDecoration(
                      labelText: 'ഫയൽ സൈസ് (Optional, ഉദാ: 45 MB)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  );
                  if (constraints.maxWidth >= 460) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: fileNameField),
                        const SizedBox(width: 12),
                        Expanded(child: fileSizeField),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      fileNameField,
                      const SizedBox(height: 12),
                      fileSizeField,
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _releaseNotesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'റിലീസ് നോട്ടുകൾ (What is new)',
                  hintText: 'ബഗ് പരിഹാരങ്ങളും പുതിയ ഫീച്ചറുകളും...',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'നിർബന്ധിത അപ്‌ഡേറ്റ് (Force Update)',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: const Text(
                  'ഓണാക്കിയാൽ അപ്‌ഡേറ്റ് ചെയ്യാതെ ആപ്പ് ഉപയോഗിക്കാൻ കഴിയില്ല',
                  style: TextStyle(fontSize: 12),
                ),
                value: _forceUpdate,
                activeThumbColor: const Color(0xFF000080),
                onChanged: (val) {
                  setState(() => _forceUpdate = val);
                  _persistFormDraft();
                },
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _handlePublish,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.publish_rounded),
                label: Text(
                  _isSubmitting
                      ? 'പ്രസിദ്ധീകരിക്കുന്നു...'
                      : 'അപ്‌ഡേറ്റ് പ്രസിദ്ധീകരിക്കുക (Publish Update)',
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

  Widget _buildApkFileUploadBox() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.indigo.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'പുതിയ APK ഫയൽ അപ്‌ലോഡ് ചെയ്യുക (.apk)',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ApkUploadBackend.values.map((b) {
              return ChoiceChip(
                label: Text(b.label, style: const TextStyle(fontSize: 11.5)),
                selected: _selectedBackend == b,
                visualDensity: VisualDensity.compact,
                onSelected: (_isUploadingApk || _isSubmitting)
                    ? null
                    : (_) => setState(() => _selectedBackend = b),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: (_isUploadingApk || _isSubmitting) ? null : _pickApkFile,
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: Text(
                  _selectedApkName.isEmpty
                      ? 'APK ഫയൽ തിരഞ്ഞെടുക്കുക (.apk)'
                      : 'മാറ്റുക ($_selectedApkName)',
                ),
              ),
              if (_selectedApkBytes != null)
                ElevatedButton.icon(
                  onPressed: (_isUploadingApk || _isSubmitting)
                      ? null
                      : _uploadSelectedApk,
                  icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                  label: Text(
                    _isUploadingApk
                        ? 'അപ്‌ലോഡ്: ${(_uploadProgress * 100).round()}%'
                        : 'ക്ലൗഡിലേക്ക് അപ്‌ലോഡ് ചെയ്യുക ($_selectedApkSizeLabel)',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                    foregroundColor: Colors.white,
                  ),
                ),
            ],
          ),
          if (_isUploadingApk) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: _uploadProgress > 0 ? _uploadProgress : null,
            ),
          ] else if (_selectedApkBytes != null) ...[
            const SizedBox(height: 6),
            Text(
              'തിരഞ്ഞെടുത്തത്: $_selectedApkName ($_selectedApkSizeLabel) — താഴെ "അപ്‌ഡേറ്റ് പ്രസിദ്ധീകരിക്കുക" അമർത്തുമ്പോൾ സ്വയം അപ്‌ലോഡ് ആയി പഴയ APK നീക്കം ചെയ്യപ്പെടും.',
              style: TextStyle(fontSize: 11.5, color: Colors.teal.shade900),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReleasesListCard() {
    final items = _overview.entries;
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
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'അപ്‌ഡേറ്റ് എൻട്രികൾ (${items.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15.5,
                  ),
                ),
                TextButton.icon(
                  onPressed: _isLoading ? null : _loadOverview,
                  icon: const Icon(Icons.refresh, size: 17),
                  label: const Text('പുതുക്കുക'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'പ്രസിദ്ധീകരിച്ച അപ്‌ഡേറ്റ് രേഖകളൊന്നും കണ്ടെത്തിയില്ല.',
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, index) => _buildReleaseEntryTile(items[index]),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildReleaseEntryTile(AdminReleaseRecord item) {
    final isBusy = _busyReleaseId == item.id;
    final dateText = item.createdAtIso.length >= 16
        ? item.createdAtIso.substring(0, 16).replaceFirst('T', ' ')
        : item.createdAtIso;
    final storageProvider = CloudStorageApkService.detectProvider(item.apkUrl);
    final storageTag = switch (storageProvider) {
      ApkStorageProvider.firebaseStorage => 'Firebase Storage',
      ApkStorageProvider.supabaseStorage => 'Supabase Storage',
      ApkStorageProvider.external => 'External URL',
      ApkStorageProvider.none => '',
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: item.isActiveLive ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.isActiveLive ? Colors.green.shade300 : Colors.grey.shade300,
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
              Text(
                'v${item.versionName.isNotEmpty ? item.versionName : '-'} (Build ${item.versionCode})',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14.5,
                ),
              ),
              if (item.isActiveLive)
                _buildBadge('LIVE', Colors.green.shade800, Colors.green.shade100),
              if (item.forceUpdate)
                _buildBadge('FORCE', Colors.red.shade800, Colors.red.shade100),
              _buildBadge(item.source, Colors.indigo.shade800, Colors.indigo.shade50),
              if (storageTag.isNotEmpty)
                _buildBadge(storageTag, Colors.teal.shade800, Colors.teal.shade50),
            ],
          ),
          if (item.fileName.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'ഫയൽ: ${item.fileName}${item.fileSize.isNotEmpty ? ' • ${item.fileSize}' : ''}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ],
          if (dateText.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'തീയതി: $dateText',
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
            ),
          ],
          if (item.apkUrl.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.apkUrl,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: Colors.blue.shade900),
            ),
          ],
          if (item.releaseNotes.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.releaseNotes,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Colors.black87),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!item.isActiveLive && item.apkUrl.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: (_busyReleaseId != null || _isSubmitting)
                      ? null
                      : () => _confirmAndActivateRelease(item),
                  icon: const Icon(Icons.publish, size: 16),
                  label: const Text('ലൈവ് ആക്കുക'),
                ),
              OutlinedButton.icon(
                onPressed: (_busyReleaseId != null || _isSubmitting)
                    ? null
                    : () => _confirmAndDeleteRelease(item),
                icon: isBusy
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_outline, size: 16),
                label: const Text('നീക്കം ചെയ്യുക (Delete)'),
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

  Widget _buildBadge(String label, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
