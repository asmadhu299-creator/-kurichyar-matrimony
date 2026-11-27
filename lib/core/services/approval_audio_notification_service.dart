import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Service that monitors profile approval status in real-time
/// and plays an audio notification when the profile transitions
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
  final Set<String> _playedUids = {};

  /// Initialize global listener attached to Firebase Auth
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

  /// Start monitoring a specific user's Firestore profile for approval
  void startListening(String uid) {
    if (uid.isEmpty || _monitoredUid == uid) return;

    stopListening();
    _monitoredUid = uid;
    _lastKnownStatus = null;
    _lastKnownIsApproved = null;

    debugPrint('🔔 [ApprovalAudio] Started monitoring approval stream for UID: $uid');

    // 1. Listen to 'kurichiyar_profiles' collection in real-time
    _profileSubscription = FirebaseFirestore.instance
        .collection('kurichiyar_profiles')
        .doc(uid)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists && snapshot.data() != null) {
        _handleStatusUpdate(uid, snapshot.data()!);
      }
    }, onError: (e) {
      debugPrint('[ApprovalAudio] Error in kurichiyar_profiles stream: $e');
    });

    // 2. Fallback listen to 'users' collection in real-time
    _usersSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists && snapshot.data() != null) {
        _handleStatusUpdate(uid, snapshot.data()!);
      }
    }, onError: (e) {
      debugPrint('[ApprovalAudio] Error in users stream: $e');
    });
  }

  /// Stop listening to Firestore streams
  void stopListening() {
    _profileSubscription?.cancel();
    _profileSubscription = null;
    _usersSubscription?.cancel();
    _usersSubscription = null;
    _monitoredUid = null;
  }

  /// Evaluates whether the profile just transitioned from 'pending' to 'approved'
  void _handleStatusUpdate(String uid, Map<String, dynamic> data) {
    final rawStatus = (data['status'] ?? data['account_status'] ?? '').toString().toLowerCase();
    final bool isApproved = data['isApproved'] == true ||
        data['is_approved'] == true ||
        rawStatus == 'approved' ||
        (data['approval_status'] ?? '').toString().toLowerCase() == 'approved';

    // If we had a prior state of 'pending' (or not approved) and now it is 'approved':
    final bool wasPending = _lastKnownStatus == 'pending' ||
        _lastKnownStatus == 'pending_approval' ||
        _lastKnownIsApproved == false;

    if (wasPending && isApproved && !_playedUids.contains(uid)) {
      _playedUids.add(uid);
      debugPrint('🎉 [ApprovalAudio] User $uid status changed to APPROVED! Triggering audio notification...');
      playApprovalSuccessTune();
    }

    _lastKnownStatus = rawStatus;
    _lastKnownIsApproved = isApproved;
  }

  /// Plays the celebration/success tune using the audioplayers package
  Future<void> playApprovalSuccessTune() async {
    try {
      // 1. Trigger tactile haptic feedback
      HapticFeedback.heavyImpact();

      // 2. Play success sound using audioplayers
      _player ??= AudioPlayer();
      await _player!.stop();
      await _player!.setVolume(1.0);

      // Primary celebration tune
      await _player!.play(AssetSource('sounds/match_celebration.mp3'));
      debugPrint('🔊 [ApprovalAudio] Success audio tune played successfully.');
    } catch (e) {
      debugPrint('[ApprovalAudio] Error playing primary audio: $e. Trying fallback...');
      try {
        await _player?.play(AssetSource('audio/match_success_ml.mp3'));
      } catch (err) {
        debugPrint('[ApprovalAudio] Error playing fallback audio: $err');
      }
    }
  }

  /// Dispose resources
  void dispose() {
    stopListening();
    _authSubscription?.cancel();
    _authSubscription = null;
    _player?.dispose();
    _player = null;
  }
}
