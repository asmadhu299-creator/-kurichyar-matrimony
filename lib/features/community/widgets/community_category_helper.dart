import 'package:flutter/widgets.dart';
import '../../../core/localization/app_strings.dart';

/// Localized label & date/time helpers for the 5 Community post categories.
class CommunityCategoryHelper {
  CommunityCategoryHelper._();

  static String label(BuildContext context, String category) =>
      switch (category) {
        'community_events' => AppStrings.of(context, 'catCommunityEvents'),
        'obituary' => AppStrings.of(context, 'catObituary'),
        'cultural_ceremony' => AppStrings.of(context, 'catCulturalCeremony'),
        'general_meeting' => AppStrings.of(context, 'catGeneralMeeting'),
        'other' => AppStrings.of(context, 'catOther'),
        _ => AppStrings.of(context, 'catCommunityEvents'),
      };

  static String formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} $hh:$mm';
  }

  static String formatDay(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }
}
