import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';

/// 🔒 പ്രൈവസി സർവീസ് (Privacy Service)
/// ബ്ലൂടൂത്ത് / NFC / പ്രോക്സിമിറ്റി ഡിറ്റക്ഷനിൽ ഫോൺ നമ്പർ ഉപയോക്താവിന്റെ ഫോൺ കോൺടാക്റ്റിൽ
/// ഉണ്ടോ എന്ന് പരിശോധിച്ച് പ്രൈവസി ലോക്ക് ഉറപ്പുവരുത്തുന്നു.
class PrivacyService {
  /// ഒരു ഫോൺ നമ്പർ ഉപയോക്താവിന്റെ ഫോൺ കോൺടാക്റ്റ് ലിസ്റ്റിൽ ഉണ്ടോ എന്ന് പരിശോധിക്കുന്നു
  static Future<bool> isNumberInUserContacts(String? phoneNumber) async {
    if (phoneNumber == null || phoneNumber.trim().isEmpty) {
      return false;
    }

    try {
      // 1. കോൺടാക്റ്റ് പെർമിഷൻ പരിശോധിക്കുന്നു / അഭ്യർത്ഥിക്കുന്നു
      bool permissionGranted = await FlutterContacts.requestPermission(readonly: true);
      if (!permissionGranted) {
        final status = await Permission.contacts.request();
        permissionGranted = status.isGranted;
      }

      if (!permissionGranted) {
        debugPrint('[PrivacyService] Contacts permission not granted.');
        return false;
      }

      // 2. ഫോൺ നമ്പർ ക്ലീൻ ചെയ്യുന്നു (അവസാന 10 അക്കങ്ങൾ മാത്രം)
      final cleanTarget = _normalizePhoneNumber(phoneNumber);
      if (cleanTarget.isEmpty) return false;

      // 3. ഫോൺ കോൺടാക്റ്റുകൾ ശേഖരിക്കുന്നു
      final contacts = await FlutterContacts.getContacts(withProperties: true);

      for (final contact in contacts) {
        for (final phone in contact.phones) {
          final cleanContactPhone = _normalizePhoneNumber(phone.number);
          if (cleanContactPhone.isNotEmpty) {
            // അവസാനത്തെ 10 അക്കങ്ങൾ തുല്യമാണോ എന്ന് ഒത്തുനോക്കുന്നു
            if (cleanContactPhone == cleanTarget ||
                cleanContactPhone.endsWith(cleanTarget) ||
                cleanTarget.endsWith(cleanContactPhone)) {
              return true;
            }
          }
        }
      }

      return false;
    } catch (e) {
      debugPrint('[PrivacyService] Error inspecting contacts: $e');
      return false;
    }
  }

  /// ഫോൺ നമ്പറിലെ അനാവശ്യ ചിഹ്നങ്ങളും രാജ്യ കോഡും നീക്കം ചെയ്യുന്നു
  static String _normalizePhoneNumber(String rawNumber) {
    final digitsOnly = rawNumber.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.length > 10) {
      return digitsOnly.substring(digitsOnly.length - 10);
    }
    return digitsOnly;
  }
}
