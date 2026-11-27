import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'update_checker.dart';

class UpdateHelper {
  /// Default play store / download URL
  static const String defaultStoreUrl =
      'https://play.google.com/store/apps/details?id=com.example.kurichiyar_matrimony';

  /// ആപ്പ് തുറക്കുമ്പോൾ അപ്ഡേറ്റ് ഡയലോഗ് കാണിക്കണമോ എന്ന് പരിശോധിക്കുന്ന ഫങ്ഷൻ
  /// 
  /// [versionKey] നൽകിയിട്ടുണ്ടെങ്കിൽ (ഉദാ: 'v1.0.4') ആ വേർഷനായിരിക്കും സേവ് ചെയ്യുക.
  /// നൽകിയിട്ടില്ലെങ്കിൽ ഫയർസ്റ്റോറിലെ ഏറ്റവും പുതിയ വേർഷൻ പരിശോധിച്ച് ഓട്ടോമാറ്റിക്കായി കണ്ടെത്തും.
  static Future<void> checkAndShowUpdateDialog(
    BuildContext context, {
    String versionKey = 'v1.0.4',
    bool forceCheckRemote = true,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // remote update details
      String targetVersion = versionKey;
      String downloadUrl = defaultStoreUrl;
      String releaseNotes =
          'പ്രധാനപ്പെട്ട ബഗ് ഫിക്സുകളും പുതിയ ഫീച്ചറുകളും ഉൾപ്പെടുത്തിയിട്ടുണ്ട്.';

      if (forceCheckRemote) {
        try {
          final details = await UpdateChecker.getUpdateDetails();
          if (details.hasUpdate) {
            targetVersion = 'v${details.latestVersion}';
            if (details.apkDownloadUrl.isNotEmpty) {
              downloadUrl = details.apkDownloadUrl;
            }
            if (details.releaseNotes.isNotEmpty) {
              releaseNotes = details.releaseNotes;
            }
          } else if (!UpdateChecker.testForceUpdate) {
            // No update available on server, don't show
            return;
          }
        } catch (e) {
          debugPrint('[UpdateHelper] Remote check warning: $e');
        }
      }

      final prefKey = 'update_shown_$targetVersion';

      // ഈ വേർഷനുള്ള അപ്ഡേറ്റ് ബോക്സ് ഇതിനകം കാണിച്ചിട്ടുണ്ടോ എന്ന് നോക്കുന്നു
      bool hasShownUpdate = prefs.getBool(prefKey) ?? false;

      // കാണിച്ചിട്ടില്ലെങ്കിൽ മാത്രം ഡയലോഗ് ബോക്സ് മുന്നിൽ കാണിക്കുക
      if (!hasShownUpdate && context.mounted) {
        // ഇത് ഒരൊറ്റ തവണ കാണിച്ചു കഴിഞ്ഞാൽ പിന്നെ കാണിക്കാത്ത രീതിയിൽ true എന്ന് സേവ് ചെയ്തു വെക്കുന്നു
        await prefs.setBool(prefKey, true);

        if (!context.mounted) return;

        showDialog(
          context: context,
          barrierDismissible: false, // പുറത്ത് തൊട്ടാൽ അടഞ്ഞുപോകാതിരിക്കാൻ
          builder: (dialogContext) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.system_update_rounded,
                    color: Color(0xFF000080),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'പുതിയ അപ്ഡേറ്റ് ലഭ്യമാണ്',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              releaseNotes,
              style: const TextStyle(
                fontSize: 14.5,
                color: Color(0xFF334155),
                height: 1.5,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  // "പിന്നീട്" അഥവാ Cancel അടിക്കുമ്പോൾ ക്ലോസ് ചെയ്യുന്നു
                  Navigator.pop(dialogContext);
                },
                child: const Text(
                  'പിന്നീട്',
                  style: TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  // അപ്ഡേറ്റ് ഡൗൺലോഡ് ചെയ്യുന്ന ലിങ്ക് ഓപ്പൺ ചെയ്യുന്നു
                  try {
                    final uri = Uri.parse(downloadUrl);
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  } catch (e) {
                    debugPrint('[UpdateHelper] Download URL launch error: $e');
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF000080),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                child: const Text(
                  'ഡൗൺലോഡ് ചെയ്യുക',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      debugPrint('[UpdateHelper] Error in checkAndShowUpdateDialog: $e');
    }
  }

  /// Reset the shown flag for testing or version release
  static Future<void> resetShownFlag({String versionKey = 'v1.0.4'}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('update_shown_$versionKey');
  }
}
