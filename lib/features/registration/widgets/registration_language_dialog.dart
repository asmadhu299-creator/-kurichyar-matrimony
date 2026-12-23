import 'package:flutter/material.dart';
import '../../../core/localization/app_lang.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/utils/mock_data.dart';

/// Modal bottom sheet allowing users to switch strictly between en, ml, and hi.
class RegistrationLanguageDialog {
  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final current = resolveAppLang(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppStrings.of(ctx, 'selectLanguage'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                _tile(ctx, 'ml', AppStrings.byLang(AppLang.ml, 'langMalayalam'), current == AppLang.ml),
                const Divider(),
                _tile(ctx, 'en', AppStrings.byLang(AppLang.en, 'langEnglish'), current == AppLang.en),
                const Divider(),
                _tile(ctx, 'hi', AppStrings.byLang(AppLang.hi, 'langHindi'), current == AppLang.hi),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _tile(BuildContext ctx, String code, String label, bool selected) {
    return ListTile(
      leading: const Icon(Icons.language, color: Color(0xFF000080)),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
      trailing: selected ? const Icon(Icons.check_circle, color: Color(0xFF000080)) : null,
      onTap: () {
        MockData().setLocale(Locale(code));
        Navigator.pop(ctx);
      },
    );
  }
}
