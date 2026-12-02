import 'package:flutter/material.dart';
import '../../../core/services/registration_route_helper.dart';

Future<bool> checkGuestPendingRedirect(BuildContext context) async {
  try {
    final status = await RegistrationRouteHelper.getUserVerificationStatus();
    if (!context.mounted) return false;
    if (status == 'pending' || status == 'rejected') {
      Navigator.pushReplacementNamed(context, '/verification_pending');
      return true;
    }
    if (status == 'approved') {
      Navigator.pushReplacementNamed(context, '/home');
      return true;
    }
  } catch (e) {
    debugPrint('[GuestScreen] Error in checkGuestPendingRedirect: $e');
  }
  return false;
}
