import 'package:flutter/material.dart';
import '../../../core/services/main_screen_access_guard.dart';
import '../../../core/services/registration_route_helper.dart';

Future<bool> checkGuestPendingRedirect(BuildContext context) async {
  try {
    final status = await RegistrationRouteHelper.getUserVerificationStatus();
    if (!context.mounted) return false;
    if (status == 'pending' || status == 'rejected') {
      Navigator.pushReplacementNamed(context, '/waiting');
      return true;
    }
    if (status == 'approved') {
      await MainScreenAccessGuard.navigateIfAllowed(context, replace: true);
      return true;
    }
  } catch (e) {
    debugPrint('[GuestScreen] Error in checkGuestPendingRedirect: $e');
  }
  return false;
}
