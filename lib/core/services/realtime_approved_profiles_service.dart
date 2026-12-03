import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'profile_approval_filter_helper.dart';

/// Real-time service that streams approved profiles using Firestore `snapshots()`.
/// Ensures newly approved profiles appear live without app restart or update.
class RealtimeApprovedProfilesService extends ChangeNotifier {
  RealtimeApprovedProfilesService._();
  static final RealtimeApprovedProfilesService instance = RealtimeApprovedProfilesService._();

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _profilesSubscription;
  List<Map<String, dynamic>> _approvedProfiles = [];
  bool _isListening = false;

  List<Map<String, dynamic>> get approvedProfiles => List.unmodifiable(_approvedProfiles);
  bool get isListening => _isListening;

  /// Begins streaming approved profiles via Firestore snapshots.
  void startStreaming({int limit = 100}) {
    if (_isListening) return;
    _isListening = true;

    try {
      _profilesSubscription = FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .limit(limit)
          .snapshots()
          .listen(
        (snapshot) {
          final List<Map<String, dynamic>> freshApproved = [];
          for (final doc in snapshot.docs) {
            final data = doc.data();
            data['id'] ??= doc.id;
            if (ProfileApprovalFilterHelper.isApprovedPublicProfile(data)) {
              freshApproved.add(data);
            }
          }
          if (!_isListening) return;
          _approvedProfiles = freshApproved;
          notifyListeners();
          debugPrint('[RealtimeApprovedProfilesService] Live approved profiles updated: ${_approvedProfiles.length}');
        },
        onError: (e) {
          debugPrint('[RealtimeApprovedProfilesService] Stream error: $e');
        },
      );
    } catch (e) {
      debugPrint('[RealtimeApprovedProfilesService] Init error: $e');
    }
  }

  /// Cancels the Firestore snapshot subscription cleanly.
  void stopStreaming() {
    _profilesSubscription?.cancel();
    _profilesSubscription = null;
    _isListening = false;
  }

  @override
  void dispose() {
    stopStreaming();
    super.dispose();
  }
}
