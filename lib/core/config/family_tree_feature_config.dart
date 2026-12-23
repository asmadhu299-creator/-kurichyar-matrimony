import 'package:flutter/material.dart';
import '../services/feature_toggle_service.dart';

/// Configuration flag for the Family Tree feature.
class FamilyTreeFeatureConfig {
  static bool get isEnabled => FeatureToggleService.instance.isFamilyTreeEnabled;

  static bool checkEnabled(BuildContext context) {
    if (!isEnabled) {
      _showDisabledNotice(context);
      return false;
    }
    return true;
  }

  static void _showDisabledNotice(BuildContext context) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('കുടുംബമാല ഫീച്ചർ ഉടൻ വരുന്നു (Coming Soon)'),
        backgroundColor: Color(0xFF000080),
        duration: Duration(seconds: 3),
      ),
    );
  }
}
