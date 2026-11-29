import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/email_registration_lookup.dart';
import '../../../core/services/profile_email_lookup_helper.dart';
import '../../../core/services/registration_route_helper.dart';
import '../../../core/utils/email_helper.dart';

/// Service to check email status during Step 1 of registration.
/// Ensures deleted profiles clear stale cache and proceed to Step 2 smoothly.
class Step1EmailCheckHelper {
  static Future<bool> canProceedToStep2({
    required BuildContext context,
    required SharedPreferences prefs,
    required String rawEmail,
  }) async {
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(rawEmail);
    if (cleanEmail.isEmpty || isSyntheticEmail(cleanEmail)) {
      return true;
    }

    // Always clear old stale session cache before evaluating a new step 1 submission
    await RegistrationRouteHelper.clearStaleSession();

    try {
      final outcome = await EmailRegistrationLookup.resolveMatrimonial(
        db: FirebaseFirestore.instance,
        prefs: prefs,
        rawEmail: cleanEmail,
      );

      final result = outcome.result;
      if (result != null) {
        if (result.isApproved && !result.isDeleted) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('ഈ ഇമെയിൽ അക്കൗണ്ട് നിലവിലുണ്ട്. ദയവായി ലോഗിൻ ചെയ്യുക.'),
                backgroundColor: Colors.orange,
              ),
            );
            Navigator.pushReplacementNamed(context, '/login');
          }
          return false;
        }

        if (result.isPending && !result.isDeleted) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('നിങ്ങളുടെ അപേക്ഷ പരിശോധനയിലാണ്. ദയവായി കാത്തിരിക്കുക.'),
                backgroundColor: Colors.blue,
              ),
            );
            Navigator.pushReplacementNamed(context, '/verification_pending');
          }
          return false;
        }
      }
    } catch (_) {}

    // For deleted, unregistered, or missing profiles: clear stale cache & proceed to Step 2
    await RegistrationRouteHelper.clearStaleSession();
    return true;
  }
}
