import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class CompatibilityAutoPostService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Force auto-posts profile cards for all approved profiles to eligible Tharavadu chats
  static Future<int> forceAutoPostAllApprovedProfiles() async {
    int totalPosted = 0;
    try {
      // ഫയർസ്റ്റോറിൽ നിന്ന് അപ്രൂവ് ആയ എല്ലാ പ്രൊഫൈലുകളും എടുക്കുന്നു
      final snapshot = await _firestore
          .collection('kurichiyar_profiles')
          .where('account_status', whereIn: ['approved', 'APPROVED', 'active', 'ACTIVE'])
          .get();

      for (final doc in snapshot.docs) {
        final profile = doc.data();
        final String profileId = doc.id;
        final count = await autoPostProfileCardToEligibleTharavads(
          profileId,
          candidateData: profile,
        );
        totalPosted += count;
      }
    } catch (e) {
      debugPrint('Error forceAutoPostAllApprovedProfiles: $e');
    }
    return totalPosted;
  }

  /// Posts a profile card for a single approved profile into all eligible Tharavadu chats
  static Future<int> autoPostProfileCardToEligibleTharavads(
    String profileId, {
    Map<String, dynamic>? candidateData,
  }) async {
    int postsCount = 0;
    try {
      Map<String, dynamic>? candidateRes = candidateData;

      if (candidateRes == null) {
        final doc = await _firestore.collection('kurichiyar_profiles').doc(profileId).get();
        if (doc.exists) {
          candidateRes = doc.data();
        }
      }

      if (candidateRes == null) return 0;

      final candidateTharavadId = (candidateRes['tharavad_id'] ??
              candidateRes['father_clan_id'] ??
              candidateRes['mother_clan_id']) as int?;
      final fClan = candidateRes['father_clan_id'] as int?;
      final mClan = candidateRes['mother_clan_id'] as int?;

      if (candidateTharavadId == null) return 0;

      // എല്ലാ തറവാട്/ക്ലാൻ ലിസ്റ്റുകളും എടുക്കുന്നു
      final clansSnapshot = await _firestore.collection('kurichiyar_clans').get();

      for (final clanDoc in clansSnapshot.docs) {
        final clan = clanDoc.data();
        final targetClanId = (clan['id'] ?? int.tryParse(clanDoc.id)) as int?;
        if (targetClanId == null) continue;

        // Skip candidate's own father/mother/candidate tharavads (incompatible clans)
        if (targetClanId == fClan ||
            targetClanId == mClan ||
            targetClanId == candidateTharavadId) {
          continue;
        }

        // എക്സോഗാമസ് റൂൾ പ്രകാരം അനുയോജ്യമായ തറവാട് ആണെന്ന് ഉറപ്പാക്കുന്നു
        final bool isCompatible = (targetClanId != fClan && targetClanId != mClan);

        if (isCompatible) {
          final postPayload = {
            'clan_id': targetClanId,
            'user_id': profileId,
            'sender_name': candidateRes['name'] ?? 'അംഗം',
            'sender_photo': candidateRes['photo_url'] ?? '',
            'text': 'അഡ്മിൻ അനുമതി നൽകിയ പുതിയ പ്രൊഫൈൽ കാർഡ്!',
            'message_type': 'PROFILE_CARD',
            'is_profile_card': true,
            'shared_profile_id': profileId,
            'candidate_taravad_id': candidateTharavadId,
            'metadata': {'shared_profile_id': profileId},
            'created_at': FieldValue.serverTimestamp(),
          };

          try {
            await _firestore
                .collection('taravad_messages')
                .add(postPayload)
                .timeout(const Duration(seconds: 5));
            postsCount++;
          } catch (err) {
            debugPrint('Error inserting profile card into taravad_messages: $err');
          }
        }
      }
    } catch (e) {
      debugPrint('Error autoPostProfileCardToEligibleTharavads: $e');
    }
    return postsCount;
  }
}
