import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Fetches custom banner URLs from live Firestore collections without dummy fallbacks.
class CustomAdBannerLoader {
  static Future<String?> fetchCustomBannerUrl({
    bool includeCoinSlots = true,
  }) async {
    if (Firebase.apps.isEmpty) return null;
    try {
      final db = FirebaseFirestore.instance;
      final res = await db.collection('registration_fee_settings').limit(2).get();
      for (final doc in res.docs) {
        final url = doc.data()['banner_url']?.toString().trim();
        if (url != null && url.isNotEmpty) return url;
      }

      if (includeCoinSlots) {
        final slotsSnap = await db
            .collection('coin_ad_slots')
            .where('status', isEqualTo: 'active')
            .limit(1)
            .get();
        if (slotsSnap.docs.isNotEmpty) {
          final url = slotsSnap.docs.first.data()['image_url']?.toString().trim();
          if (url != null && url.isNotEmpty) return url;
        }
      }
    } catch (e) {
      debugPrint('Error loading custom ad banner: $e');
    }
    return null;
  }
}
