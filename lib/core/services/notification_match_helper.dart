import 'package:firebase_auth/firebase_auth.dart';
import '../utils/mock_data.dart';
import 'profile_email_lookup_helper.dart';

/// Resolves whether a Firestore notification/message document belongs to the signed-in member.
class NotificationMatchHelper {
  static Set<String> currentTargetIds() {
    final ids = <String>{};
    final mockUser = MockData().currentUser;
    if (mockUser != null) {
      if (mockUser.id.trim().isNotEmpty) ids.add(mockUser.id.trim());
      final cleanMockEmail = ProfileEmailLookupHelper.normalizeEmail(mockUser.email);
      if (cleanMockEmail.isNotEmpty) ids.add(cleanMockEmail);
    }
    try {
      final fbUser = FirebaseAuth.instance.currentUser;
      if (fbUser != null) {
        if (fbUser.uid.trim().isNotEmpty) ids.add(fbUser.uid.trim());
        final cleanFbEmail = ProfileEmailLookupHelper.normalizeEmail(fbUser.email);
        if (cleanFbEmail.isNotEmpty) ids.add(cleanFbEmail);
      }
    } catch (_) {}
    return ids;
  }

  static bool matchesCurrentUser(Map<String, dynamic> data, {bool allowBroadcast = false}) =>
      matchesTargetIds(data, currentTargetIds(), allowBroadcast: allowBroadcast);

  static bool matchesTargetIds(
    Map<String, dynamic> data,
    Set<String> myIds, {
    bool allowBroadcast = false,
  }) {
    final targetUserId = (data['user_id'] ?? data['userId'] ?? '').toString().trim();
    final targetEmail = ProfileEmailLookupHelper.normalizeEmail(
      data['email'] ?? data['recipient_email'] ?? data['user_email'],
    );
    final rawTargetList = data['target_ids'];
    final targetIds = rawTargetList is List
        ? rawTargetList.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toSet()
        : <String>{};

    final isBroadcast = data['is_broadcast'] == true ||
        data['isBroadcast'] == true ||
        data['target'] == 'all' ||
        data['target'] == 'guest' ||
        (targetUserId.isEmpty && targetEmail.isEmpty && targetIds.isEmpty);

    if (allowBroadcast && isBroadcast) return true;
    if (myIds.isEmpty) return false;
    if (targetUserId.isNotEmpty && myIds.contains(targetUserId)) return true;
    if (targetEmail.isNotEmpty && myIds.contains(targetEmail)) return true;
    return targetIds.any(myIds.contains);
  }
}
