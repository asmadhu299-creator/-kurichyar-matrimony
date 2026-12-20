import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/services/canonical_email_routing_helper.dart';

/// Sends every signed-in account through the same approval and consent routing.
class LoginRoutingHelper {
  static Future<void> handleSuccess(
      BuildContext context, User user, String input) async {
    final emailToUse = user.email ?? (input.contains('@') ? input : '');
    final dest = await CanonicalEmailRoutingHelper.handleEmailAuthenticated(
      context: context,
      rawEmail: emailToUse,
      firebaseUser: user,
    );

    if (dest == CanonicalRouteDestination.unregistered && context.mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/register', (_) => false);
    }
  }
}
