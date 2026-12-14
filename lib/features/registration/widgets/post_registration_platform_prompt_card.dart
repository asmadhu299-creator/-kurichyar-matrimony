import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/services/in_app_update/in_app_update_models.dart';
import '../../../core/services/in_app_update/remote_update_resolver.dart';

/// Shown on Flutter Web right after registration submission so visitors get
/// the live Admin-uploaded Android APK install prompt on Android devices, or a
/// clear Registration-Only notice on iPhone / iOS browsers.
class PostRegistrationPlatformPromptCard extends StatefulWidget {
  const PostRegistrationPlatformPromptCard({super.key});

  @override
  State<PostRegistrationPlatformPromptCard> createState() =>
      _PostRegistrationPlatformPromptCardState();
}

class _PostRegistrationPlatformPromptCardState
    extends State<PostRegistrationPlatformPromptCard> {
  AppVersionInfo? _activeApk;
  bool _loading = true;

  bool get _isIosWeb => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    if (kIsWeb && !_isIosWeb) {
      _loadLatestApk();
    } else {
      _loading = false;
    }
  }

  Future<void> _loadLatestApk() async {
    try {
      final info = await RemoteUpdateResolver.fetchActiveVersionInfo();
      if (!mounted) return;
      setState(() {
        _activeApk = info;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _launchApkDownload(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const SizedBox.shrink();

    if (_isIosWeb) {
      return Card(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.blueGrey.shade200),
        ),
        color: const Color(0xFFF8FAFC),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.blueGrey.shade100,
                    child: Icon(
                      Icons.phone_iphone_rounded,
                      color: Colors.blueGrey.shade800,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'iPhone / iOS രജിസ്ട്രേഷൻ അറിയിപ്പ്',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'iPhone (iOS) ഉപകരണങ്ങളിൽ Android APK ഇൻസ്റ്റാൾ ചെയ്യാൻ കഴിയില്ല (Registration-Only on iPhone). നിങ്ങളുടെ പ്രൊഫൈൽ രജിസ്ട്രേഷൻ പൂർത്തിയായിട്ടുണ്ട് — അഡ്മിൻ അംഗീകാരത്തിന് ശേഷം ഈ വെബ്സൈറ്റ് വഴി തന്നെ തുടർന്നും ലോഗിൻ ചെയ്യാം.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: Color(0xFF334155),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final apk = _activeApk;
    final hasLiveApk = apk != null && apk.isEligibleForDelivery;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: hasLiveApk ? Colors.green.shade300 : Colors.grey.shade300,
        ),
      ),
      color: hasLiveApk ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: hasLiveApk
                      ? Colors.green.shade100
                      : Colors.blueGrey.shade100,
                  child: Icon(
                    Icons.android_rounded,
                    color: hasLiveApk
                        ? Colors.green.shade800
                        : Colors.blueGrey.shade700,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Android ആപ്പ് ഇൻസ്റ്റാൾ ചെയ്യുക',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_loading)
              const LinearProgressIndicator()
            else if (hasLiveApk) ...[
              Text(
                'രജിസ്ട്രേഷൻ പൂർത്തിയായി! വേഗത്തിലുള്ള നോട്ടിഫിക്കേഷനും കോളുകൾക്കുമായി ഏറ്റവും പുതിയ Android APK (v${apk.versionName} • Build ${apk.versionCode}) ഇൻസ്റ്റാൾ ചെയ്യുക.',
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: Color(0xFF1E293B),
                ),
              ),
              if (apk.fileName.isNotEmpty || apk.fileSize.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  [
                    if (apk.fileName.isNotEmpty) apk.fileName,
                    if (apk.fileSize.isNotEmpty) apk.fileSize,
                  ].join(' • '),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.green.shade900,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () => _launchApkDownload(apk.apkUrl),
                icon: const Icon(Icons.download_rounded),
                label: const Text('Android APK ഡൗൺലോഡ് ചെയ്യുക'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF15803D),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ] else ...[
              const Text(
                'നിലവിൽ ഡൗൺലോഡ് ചെയ്യാൻ പുതിയ Android APK ലഭ്യമല്ല (Admin അപ്‌ലോഡ് ചെയ്യുമ്പോൾ ഇവിടെ ലഭ്യമാകും). പ്രൊഫൈൽ അഡ്മിൻ അംഗീകാരത്തിനായി വെബ്സൈറ്റിൽ തുടരുക.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: Color(0xFF475569),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
