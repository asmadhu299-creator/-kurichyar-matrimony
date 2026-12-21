import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../backend/canonical_identity.dart';
import 'email_registration_lookup.dart';
import 'main_screen_access_guard.dart';
import 'profile_email_lookup_helper.dart';
import 'registration_route_helper.dart';
import 'session_identity_guard.dart';

enum CanonicalRouteDestination {
  approvedHome,
  pendingWaiting,
  unregistered,
}

/// Single unified routing helper across Login, Google Sign-In, and Email OTP Connect.
/// Ensures identical email lookup and routing rules everywhere.
class CanonicalEmailRoutingHelper {
  static Future<CanonicalRouteDestination> handleEmailAuthenticated({
    required BuildContext context,
    required String rawEmail,
    User? firebaseUser,
    bool shouldNavigateOnUnregistered = true,
  }) async {
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
      rawEmail.isNotEmpty ? rawEmail : firebaseUser?.email,
    );

    final prefs = await SharedPreferences.getInstance();
    final user = firebaseUser ?? FirebaseAuth.instance.currentUser;

    if (cleanEmail.isEmpty && user == null) {
      if (context.mounted && shouldNavigateOnUnregistered) {
        Navigator.pushNamedAndRemoveUntil(context, '/guest', (_) => false);
      }
      return CanonicalRouteDestination.unregistered;
    }

    try {
      final outcome = await EmailRegistrationLookup.resolveMatrimonial(
        db: FirebaseFirestore.instance,
        prefs: prefs,
        uid: user?.uid,
        rawEmail: cleanEmail,
      );

      final result = outcome.result;

      if (result != null) {
        // Deleted profile -> Allow fresh registration
        if (result.isDeleted || result.status == 'deleted') {
          await RegistrationRouteHelper.clearStaleSession();
          if (context.mounted && shouldNavigateOnUnregistered) {
            Navigator.pushNamedAndRemoveUntil(
                context, '/register', (_) => false);
          }
          return CanonicalRouteDestination.unregistered;
        }

        // Approved profile -> Strictly verify waiting consent + double approval before Main Home Screen
        if (result.isApproved) {
          final resolvedUid = result.effectiveUid ??
              CanonicalIdentity.resolveEmailUid(
                email: cleanEmail,
                fallbackUid: user?.uid,
                rawData: result.data,
              );
          final check = result.data == null
              ? null
              : await CanonicalIdentity.verifyDoubleApproval(
                  db: FirebaseFirestore.instance,
                  emailUid: resolvedUid,
                  primaryData: result.data!,
                  requireWaitingConsent: true,
                );
          if (check?.approved == true) {
            await RegistrationRouteHelper.persistWebSession(
              uid: resolvedUid,
              email: cleanEmail,
              authUid: user?.uid,
              status: 'approved',
              isSubmitted: false,
              consentAccepted: true,
            );
            await SessionIdentityGuard.recordApprovedOwner(
              prefs,
              uid: resolvedUid,
              email: cleanEmail,
              consentAccepted: true,
            );
            MainScreenAccessGuard.markSessionVerified(
              resolvedUid,
              authUid: user?.uid,
            );
            if (context.mounted) {
              Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
            }
            return CanonicalRouteDestination.approvedHome;
          }

          if (check?.hadTransientError == true) {
            final validLocal = SessionIdentityGuard.isLocalApprovalValidForUser(
              prefs,
              uid: resolvedUid,
              email: cleanEmail,
              requireWaitingConsent: true,
            );
            if (validLocal) {
              MainScreenAccessGuard.markSessionVerified(
                resolvedUid,
                authUid: user?.uid,
              );
              if (context.mounted) {
                Navigator.pushNamedAndRemoveUntil(
                    context, '/home', (_) => false);
              }
              return CanonicalRouteDestination.approvedHome;
            }
            if (context.mounted) {
              Navigator.pushNamedAndRemoveUntil(
                  context, '/waiting', (_) => false);
            }
            return CanonicalRouteDestination.pendingWaiting;
          }

          await RegistrationRouteHelper.persistWebSession(
            uid: resolvedUid,
            email: cleanEmail,
            authUid: user?.uid,
            status: 'pending',
            isSubmitted: true,
          );
          if (context.mounted) {
            Navigator.pushNamedAndRemoveUntil(
                context, '/waiting', (_) => false);
          }
          return CanonicalRouteDestination.pendingWaiting;
        }

        // Pending profile -> Route directly to Verification Pending Screen
        if (result.isPending || result.isRegistered) {
          await RegistrationRouteHelper.persistWebSession(
            uid: result.effectiveUid ??
                CanonicalIdentity.resolveEmailUid(
                  email: cleanEmail,
                  fallbackUid: user?.uid,
                ),
            email: cleanEmail,
            authUid: user?.uid,
            status: 'pending',
            isSubmitted: true,
          );
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                    'ഈ ഇമെയിലിൽ അപേക്ഷ നിലവിലുണ്ട്. നിങ്ങളുടെ അപേക്ഷ പരിശോധനയിലാണ്.'),
                backgroundColor: Colors.blue,
              ),
            );
            Navigator.pushNamedAndRemoveUntil(
                context, '/waiting', (_) => false);
          }
          return CanonicalRouteDestination.pendingWaiting;
        }
      }
    } catch (e) {
      debugPrint('[CANONICAL_ROUTING] Error in resolveMatrimonial: $e');
      final fallbackOwner = CanonicalIdentity.resolveEmailUid(
        email: cleanEmail,
        fallbackUid: user?.uid,
      );
      if (SessionIdentityGuard.isLocalApprovalValidForUser(
        prefs,
        uid: fallbackOwner,
        email: cleanEmail,
        requireWaitingConsent: true,
      )) {
        MainScreenAccessGuard.markSessionVerified(
          fallbackOwner,
          authUid: user?.uid,
        );
        if (context.mounted) {
          Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
        }
        return CanonicalRouteDestination.approvedHome;
      }
    }

    // First-time email / no profile found -> Route directly to Register Screen
    await RegistrationRouteHelper.persistWebSession(
      uid: CanonicalIdentity.resolveEmailUid(
        email: cleanEmail,
        fallbackUid: user?.uid,
      ),
      email: cleanEmail,
      authUid: user?.uid,
      status: 'unregistered',
      isSubmitted: false,
    );
    if (context.mounted && shouldNavigateOnUnregistered) {
      Navigator.pushNamedAndRemoveUntil(context, '/register', (_) => false);
    }
    return CanonicalRouteDestination.unregistered;
  }
}
