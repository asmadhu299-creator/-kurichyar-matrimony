import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import '../utils/mock_data.dart';
import 'verified_entitlement_registry.dart';

class FeatureAccessService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Checks if the current user has access to a specific feature.
  /// If the feature is premium-only and the user is not premium, it shows an upgrade prompt.
  /// Returns `true` if access is granted, `false` otherwise.
  static Future<bool> checkAccess(
    BuildContext context,
    String featureName,
  ) async {
    try {
      Map<String, dynamic>? response;

      // 1. ആദ്യം ഡോക്യുമെന്റ് ഐഡി (featureName) വെച്ച് നോക്കുന്നു
      final docSnap = await _firestore
          .collection('feature_settings')
          .doc(featureName)
          .get();

      if (docSnap.exists) {
        response = docSnap.data();
      } else {
        // 2. ഇല്ലെങ്കിൽ 'feature_name' ഫീൽഡ് വെച്ച് ക്വറി ചെയ്യുന്നു
        final querySnap = await _firestore
            .collection('feature_settings')
            .where('feature_name', isEqualTo: featureName)
            .limit(1)
            .get();

        if (querySnap.docs.isNotEmpty) {
          response = querySnap.docs.first.data();
        }
      }

      if (response == null) {
        // Feature not found in DB, assume it's free/allowed by default
        return true;
      }

      final bool isPremiumOnly = response['is_premium_only'] == true;
      final String displayLabel = response['display_label'] ?? 'This Feature';

      if (!isPremiumOnly) {
        return true; // Feature is free
      }

      // Feature is premium-only. Check user's premium status.
      final user = MockData().currentUser;
      if (user == null) {
        // User not logged in, deny access
        return false;
      }

      await MockData().syncUserSubscriptionFromFirestore(user.id);
      final currentUser = MockData().currentUser;
      final bool isPremiumUser = currentUser != null &&
          VerifiedEntitlementRegistry.isActiveFor(currentUser);

      if (isPremiumUser) {
        return true; // User has premium access
      }

      // User is free but feature is premium. Block access and show prompt.
      if (context.mounted) {
        _showPremiumUpgradePrompt(context, displayLabel);
      }
      return false;
    } catch (e) {
      debugPrint('Error checking feature access: $e');
      return false;
    }
  }

  static void _showPremiumUpgradePrompt(
    BuildContext context,
    String featureName,
  ) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.rectangle,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 10.0,
                offset: Offset(0.0, 10.0),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange.shade100,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.star, size: 48, color: Colors.orange),
              ),
              const SizedBox(height: 24),
              const Text(
                'Premium Upgrade Required',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF000080),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                'Unlock "$featureName" and many other exclusive tools by upgrading to a Premium Membership today!',
                style: const TextStyle(fontSize: 14, color: Colors.black54),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    // Optional: Navigate to premium purchase screen
                    // Navigator.pushNamed(context, '/premium_upgrade');
                  },
                  child: const Text(
                    'Upgrade to Premium',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                },
                child: const Text(
                  'Maybe Later',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
