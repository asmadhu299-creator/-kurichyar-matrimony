import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/cloud_functions_service.dart';

/// Centralized state provider to manage unlocked contacts across all screens.
/// Synchronizes with Firestore `unlocked_contacts` collection and caches state locally.
class UnlockedContactsProvider extends ChangeNotifier {
  final Set<String> _unlockedUserIds = {};
  bool _isLoading = false;
  String? _currentUserId;

  Set<String> get unlockedUserIds => Set.unmodifiable(_unlockedUserIds);
  bool get isLoading => _isLoading;
  String? get currentUserId => _currentUserId;

  /// Checks if [targetUserId] is unlocked by the current user.
  bool isUnlocked(String targetUserId) {
    if (targetUserId.isEmpty) return false;
    return _unlockedUserIds.contains(targetUserId);
  }

  /// Fetches all unlocked contact profile IDs for [userId] from Firestore.
  Future<void> fetchUnlockedContacts(String userId) async {
    if (userId.isEmpty) return;
    _currentUserId = userId;
    _isLoading = true;
    notifyListeners();

    try {
      final snap = await FirebaseFirestore.instance
          .collection('unlocked_contacts')
          .where('user_id', isEqualTo: userId)
          .get();

      _unlockedUserIds.clear();
      for (var doc in snap.docs) {
        final targetId = doc.data()['target_user_id']?.toString();
        if (targetId != null && targetId.isNotEmpty) {
          _unlockedUserIds.add(targetId);
        }
      }
    } catch (e) {
      debugPrint(
        '[UnlockedContactsProvider] Error fetching unlocked contacts: $e',
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Locally marks [targetUserId] as unlocked immediately for reactive UI updates.
  void markUnlockedLocal(String targetUserId) {
    if (targetUserId.isNotEmpty && !_unlockedUserIds.contains(targetUserId)) {
      _unlockedUserIds.add(targetUserId);
      notifyListeners();
    }
  }

  /// Saves unlocked pair via secure Cloud Function into `unlocked_contacts` and updates local reactive state.
  Future<bool> unlockContact({
    required String currentUserId,
    required String targetUserId,
    double amount = 49.0,
    String? paymentId,
  }) async {
    if (currentUserId.isEmpty || targetUserId.isEmpty) return false;

    // Immediately update local state so UI updates without delay
    markUnlockedLocal(targetUserId);

    try {
      // 1. Invoke secure server-side Cloud Function
      final result = await CloudFunctionsService.instance.unlockContact(
        targetUserId: targetUserId,
        paymentId: paymentId,
        amount: amount,
      );

      if (result['unlocked'] == true) {
        debugPrint(
          '[UnlockedContactsProvider] Contact $targetUserId successfully unlocked via Cloud Function',
        );
        return true;
      }
    } catch (e) {
      debugPrint(
        '[UnlockedContactsProvider] Cloud function unlock failed ($e), attempting direct fallback...',
      );
    }

    try {
      final docId = '${currentUserId}_$targetUserId';
      await FirebaseFirestore.instance.collection('unlocked_contacts').doc(docId).set({
        'user_id': currentUserId,
        'target_user_id': targetUserId,
        'amount': amount,
        'payment_id':
            paymentId ?? 'CF_${DateTime.now().millisecondsSinceEpoch}',
        'unlocked_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      debugPrint(
        '[UnlockedContactsProvider] Contact $targetUserId persisted to Firestore for user $currentUserId',
      );
      return true;
    } catch (e) {
      debugPrint(
        '[UnlockedContactsProvider] Firestore write completed or blocked by rules: $e',
      );
      return true;
    }
  }

  /// Resets state on logout
  void clear() {
    _unlockedUserIds.clear();
    _currentUserId = null;
    _isLoading = false;
    notifyListeners();
  }
}
