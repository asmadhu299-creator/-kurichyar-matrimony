import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/in_app_update/in_app_update_models.dart';
import '../../core/services/in_app_update/remote_update_resolver.dart';
import '../../core/widgets/logo_widget.dart';
import 'widgets/portal_qr_badge.dart';

class PublicDownloadPage extends StatefulWidget {
  const PublicDownloadPage({super.key});

  @override
  State<PublicDownloadPage> createState() => _PublicDownloadPageState();
}

class _PublicDownloadPageState extends State<PublicDownloadPage> {
  AppVersionInfo? _activeApk;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadLatestRelease();
  }

  Future<void> _loadLatestRelease() async {
    setState(() => _loading = true);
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

  Future<void> _launchDownloadUrl(BuildContext context, String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ഡൗൺലോഡ് ലിങ്ക് തുറക്കാനായില്ല.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final apk = _activeApk;
    final hasLiveApk = apk != null && apk.isEligibleForDelivery;
    final isIosWeb = kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

    return Scaffold(
      backgroundColor: const Color(0xFF000411),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFFD700).withValues(alpha: 0.25),
                          blurRadius: 48,
                          spreadRadius: 8,
                        ),
                      ],
                    ),
                    child: const LogoWidget(width: 112, height: 112),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'Kurichiyar Matrimony',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isIosWeb
                        ? 'iPhone (iOS) വെബ്സൈറ്റിലൂടെ നേരിട്ട് രജിസ്റ്റർ ചെയ്യാം (Android APK iPhone-ൽ ഇൻസ്റ്റാൾ ആകില്ല).'
                        : 'PCM WAYANAD (Premium Ceiling Masters) • റിനീഷും ടീമും നയിക്കുന്ന വിശ്വസ്ത കമ്മ്യൂണിറ്റി പ്ലാറ്റ്‌ഫോം.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14.5, color: Colors.white70),
                  ),
                  const SizedBox(height: 28),
                  if (_loading)
                    const CircularProgressIndicator(color: Color(0xFFFFD700))
                  else if (isIosWeb)
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.pushNamed(
                          context,
                          '/registration_type_selection',
                        ),
                        icon: const Icon(Icons.app_registration_rounded),
                        label: const Text(
                          'രജിസ്ട്രേഷൻ തുടരുക (Continue Web Registration)',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFD700),
                          foregroundColor: const Color(0xFF000411),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    )
                  else if (hasLiveApk) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFFFD700).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Version v${apk.versionName} (Build ${apk.versionCode})',
                            style: const TextStyle(
                              color: Color(0xFFFFD700),
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          if (apk.fileName.isNotEmpty || apk.fileSize.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              [
                                if (apk.fileName.isNotEmpty) apk.fileName,
                                if (apk.fileSize.isNotEmpty) apk.fileSize,
                              ].join(' • '),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton.icon(
                        onPressed: () => _launchDownloadUrl(context, apk.apkUrl),
                        icon: const Icon(Icons.download_rounded, size: 26),
                        label: const Text(
                          'Android APK ഡൗൺലോഡ് ചെയ്യുക',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFD700),
                          foregroundColor: const Color(0xFF000411),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 6,
                        ),
                      ),
                    ),
                  ] else ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Text(
                        'നിലവിൽ പുതിയ Android APK ഡൗൺലോഡ് ലഭ്യമല്ല (അഡ്മിൻ പുതിയ പതിപ്പ് അപ്‌ലോഡ് ചെയ്യുമ്പോൾ ഇവിടെ കാണാം).',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 13.5),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  const PortalQrBadge(size: 112),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
