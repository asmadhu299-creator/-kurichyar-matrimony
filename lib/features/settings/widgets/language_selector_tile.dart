import 'package:flutter/material.dart';
import '../../../core/localization/app_lang.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/localization_service.dart';
import '../../../core/utils/mock_data.dart';

/// Modular zero-mix language selector tile for Settings & Guest Settings.
/// Switches instantly across `en`, `ml`, and `hi` with zero overflow.
class LanguageSelectorTile extends StatelessWidget {
  const LanguageSelectorTile({super.key, this.leading});
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([MockData(), LocalizationService.instance]),
      builder: (context, _) {
        final activeLang = resolveAppLang(context);
        final activeLocale = Locale(appLangCode(activeLang));
        return ListTile(
          leading: leading ?? const Icon(Icons.language, color: Color(0xFF000080)),
          title: Text(
            AppStrings.of(context, 'languageLabel'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          subtitle: Text(
            AppStrings.of(context, 'languageNativeName'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
          trailing: DropdownButton<Locale>(
            value: activeLocale,
            underline: const SizedBox.shrink(),
            onChanged: (Locale? locale) {
              if (locale == null) return;
              final next = appLangFromCode(locale.languageCode);
              MockData().setLocale(locale);
              LocalizationService.instance.setLanguage(appLangServiceName(next));
            },
            items: [
              DropdownMenuItem(value: const Locale('en'), child: Text(AppStrings.of(context, 'langEnglish'))),
              DropdownMenuItem(value: const Locale('ml'), child: Text(AppStrings.of(context, 'langMalayalam'))),
              DropdownMenuItem(value: const Locale('hi'), child: Text(AppStrings.of(context, 'langHindi'))),
            ],
          ),
        );
      },
    );
  }
}
