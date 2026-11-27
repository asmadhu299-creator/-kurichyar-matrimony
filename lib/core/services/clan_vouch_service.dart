import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_profile.dart';
import '../utils/mock_data.dart';

class ClanVouchService {
  ClanVouchService._();
  static final ClanVouchService instance = ClanVouchService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Check if the viewer has already vouched for this candidate
  Future<bool> hasUserVouched(
    String targetProfileId,
    String currentUserId,
  ) async {
    if (targetProfileId.isEmpty || currentUserId.isEmpty) return false;
    try {
      final docId = '${targetProfileId}_$currentUserId';
      final doc = await _firestore.collection('profile_vouches').doc(docId).get();
      return doc.exists;
    } catch (e) {
      debugPrint('hasUserVouched check: $e');
      return false;
    }
  }

  /// Get list of vouches for a profile
  Future<List<Map<String, dynamic>>> getVouchesForProfile(
    String targetProfileId,
  ) async {
    try {
      final snapshot = await _firestore
          .collection('profile_vouches')
          .where('vouched_for', isEqualTo: targetProfileId)
          .orderBy('created_at', descending: true)
          .get();

      return snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
    } catch (e) {
      debugPrint('Error getting vouches: $e');
      return [];
    }
  }

  /// Submit a new vouch
  Future<bool> submitVouch({
    required String targetProfileId,
    required UserProfile currentUser,
    String? notes,
  }) async {
    final bool isElder = currentUser.isElder;
    final String vouchType = isElder ? 'elder_vouch' : 'member_vouch';
    final int tharavaduId = currentUser.tharavaduId;
    final String docId = '${targetProfileId}_${currentUser.id}';

    try {
      // 1. ഫയർസ്റ്റോറിലേക്ക് vouch വിവരങ്ങൾ സേവ് ചെയ്യുന്നു (Duplicate വരാതിരിക്കാൻ custom docId)
      await _firestore.collection('profile_vouches').doc(docId).set({
        'vouched_for': targetProfileId,
        'vouched_by': currentUser.id,
        'vouched_by_name': currentUser.fullName,
        'vouched_by_avatar': currentUser.avatarUrl,
        'vouched_by_tharavadu': currentUser.tharavadu,
        'is_elder': isElder,
        'vouch_type': vouchType,
        'tharavadu_id': tharavaduId,
        'notes': notes,
        'created_at': FieldValue.serverTimestamp(),
      });

      // 2. ആ പ്രൊഫൈലിലുള്ള ആകെ vouches എണ്ണം എടുക്കുന്നു
      final allVouches = await _firestore
          .collection('profile_vouches')
          .where('vouched_for', isEqualTo: targetProfileId)
          .get();

      int elderCount = 0;
      int memberCount = 0;

      for (final doc in allVouches.docs) {
        if (doc.data()['vouch_type'] == 'elder_vouch') {
          elderCount++;
        } else {
          memberCount++;
        }
      }

      // 3. ട്രസ്റ്റ് ബാഡ്ജ് നിശ്ചയിക്കുന്നു
      String trustBadge = 'standard';
      if (elderCount >= 5) {
        trustBadge = 'gold';
      } else if (elderCount >= 2) {
        trustBadge = 'silver';
      }

      // 4. ഫയർസ്റ്റോറിലെ പ്രൊഫൈൽ അപ്‌ഡേറ്റ് ചെയ്യുന്നു
      await _firestore.collection('kurichiyar_profiles').doc(targetProfileId).set({
        'elder_vouches_count': elderCount,
        'member_vouches_count': memberCount,
        'trust_badge': trustBadge,
      }, SetOptions(merge: true));

      // 5. ലോക്കൽ മോക്ക് ഡാറ്റ അപ്‌ഡേറ്റ് ചെയ്യുന്നു
      final index = MockData().profiles.indexWhere(
            (p) => p.id == targetProfileId,
          );
      if (index != -1) {
        final old = MockData().profiles[index];
        MockData().profiles[index] = old.copyWith(
          elderVouchesCount: elderCount,
          memberVouchesCount: memberCount,
          trustBadge: trustBadge,
        );
      }

      return true;
    } catch (e) {
      debugPrint('Error submitting vouch: $e');

      // Offline / Error fallback
      final index = MockData().profiles.indexWhere(
            (p) => p.id == targetProfileId,
          );
      if (index != -1) {
        final old = MockData().profiles[index];
        final newElderCount = old.elderVouchesCount + (isElder ? 1 : 0);
        final newMemberCount = old.memberVouchesCount + (isElder ? 0 : 1);
        final newBadge = newElderCount >= 5
            ? 'gold'
            : (newElderCount >= 2 ? 'silver' : 'standard');
        MockData().profiles[index] = old.copyWith(
          elderVouchesCount: newElderCount,
          memberVouchesCount: newMemberCount,
          trustBadge: newBadge,
        );
      }
      return true;
    }
  }
}
