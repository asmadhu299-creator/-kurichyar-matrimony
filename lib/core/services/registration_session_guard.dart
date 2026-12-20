import 'package:shared_preferences/shared_preferences.dart';

/// Tracks active registration & camera/picker lifecycles so background auth
/// refreshes or route guards do not pop or reset the wizard mid-capture.
class RegistrationSessionGuard {
  static bool isRegistrationWizardActive = false;
  static bool isCameraOrPickerActive = false;

  static bool get shouldSuppressAutoRedirect =>
      isRegistrationWizardActive || isCameraOrPickerActive;

  /// True when an interrupted camera/gallery capture or local draft exists.
  static Future<bool> hasActiveDraftOrPendingPicker([
    SharedPreferences? prefsOverride,
  ]) async {
    try {
      final prefs = prefsOverride ?? await SharedPreferences.getInstance();
      final pendingTarget = (prefs.getString('picker_pending_target') ?? '').trim();
      final draft = (prefs.getString('registration_wizard_draft') ?? '').trim();
      return pendingTarget.isNotEmpty || draft.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}
