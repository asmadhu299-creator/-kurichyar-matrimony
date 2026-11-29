import 'package:flutter/material.dart';
import '../../../core/utils/mock_data.dart';
import '../services/registration_localizer.dart';

/// Modal bottom sheet allowing users to switch language between Malayalam and English only.
class RegistrationLanguageDialog {
  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final currentLang = RegistrationLocalizer.lang(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  RegistrationLocalizer.languageSelection(context),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Text('💡', style: TextStyle(fontSize: 20)),
                  title: const Text('മലയാളം (Malayalam)', style: TextStyle(fontWeight: FontWeight.bold)),
                  trailing: currentLang == 'ml' ? const Icon(Icons.check_circle, color: Color(0xFF000080)) : null,
                  onTap: () {
                    MockData().setLocale(const Locale('ml'));
                    Navigator.pop(ctx);
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Text('🌐', style: TextStyle(fontSize: 20)),
                  title: const Text('English', style: TextStyle(fontWeight: FontWeight.bold)),
                  trailing: currentLang == 'en' ? const Icon(Icons.check_circle, color: Color(0xFF000080)) : null,
                  onTap: () {
                    MockData().setLocale(const Locale('en'));
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
