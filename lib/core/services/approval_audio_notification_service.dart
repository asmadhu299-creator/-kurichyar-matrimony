import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'profile_email_lookup_helper.dart';

/// Service that monitors profile approval status in real-time
/// and plays an audio notification ONCE when the profile transitions
/// from 'pending' to 'approved'.
class ApprovalAudioNotificationService {
  ApprovalAudioNotificationService._();
  static final ApprovalAudioNotificationService instance =
      ApprovalAudioNotificationService._();

  AudioPlayer? _player;
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _usersSubscription;

  String? _monitoredUid;
  String? _lastKnownStatus;
  bool? _lastKnownIsApproved;
  final Set<String> _playedKeys = {};

  void init() {
    _authSubscription?.cancel();
    _authSubscription =
        FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        startListening(user.uid);
      } else {
        stopListening();
      }
    });

    final current = FirebaseAuth.instance.currentUser;
    if (current != null) {
      startListening(current.uid);
    }
  }

  void startListening(String uid) {
    if (uid.isEmpty || _monitoredUid == uid) return;

    stopListening();
    _monitoredUid = uid;
    _lastKnownStatus = null;
    _lastKnownIsApproved = null;

    _profileSubscription = FirebaseFirestore.instance
        .collection('kurichiyar_profiles')
        .doc(uid)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists && snapshot.data() != null) {
        _handleStatusUpdate(uid, snapshot.data()!);
      }
    }, onError: (_) {});

    _usersSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists && snapshot.data() != null) {
        _handleStatusUpdate(uid, snapshot.data()!);
      }
    }, onError: (_) {});
  }

  void stopListening() {
    _profileSubscription?.cancel();
    _profileSubscription = null;
    _usersSubscription?.cancel();
    _usersSubscription = null;
    _monitoredUid = null;
  }

  void _handleStatusUpdate(String uid, Map<String, dynamic> data) {
    final rawStatus = (data['status'] ?? data['account_status'] ?? '').toString().toLowerCase();
    final bool isApproved = data['isApproved'] == true ||
        data['is_approved'] == true ||
        rawStatus == 'approved' ||
        (data['approval_status'] ?? '').toString().toLowerCase() == 'approved';

    final bool wasPending = _lastKnownStatus == 'pending' ||
        _lastKnownStatus == 'pending_approval' ||
        _lastKnownIsApproved == false;

    if (wasPending && isApproved) {
      final email = ProfileEmailLookupHelper.normalizeEmail(data['email']?.toString());
      playApprovalSuccessTuneOnce(uid: uid, email: email);
    }

    _lastKnownStatus = rawStatus;
    _lastKnownIsApproved = isApproved;
  }

  /// Plays the celebration tune ONCE and persists a flag so it never repeats.
  Future<void> playApprovalSuccessTuneOnce({required String uid, String? email}) async {
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(email ?? FirebaseAuth.instance.currentUser?.email);
    final key = 'approval_sound_played_${cleanEmail.isNotEmpty ? cleanEmail : uid}';

    if (_playedKeys.contains(key)) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final alreadyPlayed = prefs.getBool(key) ?? false;
      if (alreadyPlayed) {
        _playedKeys.add(key);
        return;
      }

      // Check Firestore doc 'approval_sound_played' field for durable persistence
      final targetDocId = uid.isNotEmpty ? uid : cleanEmail;
      if (targetDocId.isNotEmpty) {
        try {
          final snap = await FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(targetDocId).get();
          if (snap.exists && snap.data()?['approval_sound_played'] == true) {
            await prefs.setBool(key, true);
            _playedKeys.add(key);
            return;
          }
        } catch (_) {}
      }

      await prefs.setBool(key, true);
      _playedKeys.add(key);

      if (targetDocId.isNotEmpty) {
        try {
          await FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(targetDocId).set({
            'approval_sound_played': true,
          }, SetOptions(merge: true));
        } catch (_) {}
      }

      await playApprovalSuccessTune();
    } catch (e) {
      debugPrint('Approval sound flag notice: $e');
    }
  }

  Future<void> playApprovalSuccessTune() async {
    try {
      HapticFeedback.heavyImpact();
      _player ??= AudioPlayer();
      await _player!.stop();
      await _player!.setVolume(1.0);
      await _player!.play(AssetSource('sounds/match_celebration.mp3'));
    } catch (e) {
      debugPrint('[ApprovalAudio] Audio play notice: $e');
    }
  }

  void dispose() {
    stopListening();
    _authSubscription?.cancel();
    _authSubscription = null;
    _player?.dispose();
    _player = null;
  }
}
