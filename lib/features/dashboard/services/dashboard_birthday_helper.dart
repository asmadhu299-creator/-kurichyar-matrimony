import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/widgets/birthday_overlay.dart';

/// Displays the yearly birthday overlay once per user birthday.
Future<void> showDashboardBirthdayIfDue(BuildContext context) async {
  final me = MockData().currentUser;
  final now = DateTime.now();
  if (me?.dob == null || me!.dob!.month != now.month || me.dob!.day != now.day) {
    return;
  }
  final prefs = await SharedPreferences.getInstance();
  final key = 'hasShownBirthdayOverlay_${now.year}';
  if (prefs.getBool(key) ?? false) return;
  await prefs.setBool(key, true);
  if (!context.mounted) return;
  showDialog(
    context: context,
    useSafeArea: false,
    barrierDismissible: false,
    builder: (ctx) => BirthdayOverlay(
      profilePhotoUrl: me.photoUrl,
      onClose: () => Navigator.pop(ctx),
    ),
  );
}
