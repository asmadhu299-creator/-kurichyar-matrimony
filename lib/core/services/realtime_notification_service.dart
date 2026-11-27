import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:audioplayers/audioplayers.dart';
import 'notification_manager.dart';
import '../utils/app_toast.dart';
import '../utils/haptic_helper.dart';

class RealtimeNotificationService {
  RealtimeNotificationService._();
  static final RealtimeNotificationService instance =
      RealtimeNotificationService._();

  StreamSubscription? _dbNotificationStream;
  final AudioPlayer _audioPlayer = AudioPlayer();

  /// Starts listening for realtime user notifications from Firebase Firestore
  void startListening(String userId) {
    if (userId.isEmpty || userId == 'guest') return;

    stopListening();

    try {
      bool isInitial = true;
      _dbNotificationStream = FirebaseFirestore.instance
          .collection('notifications')
          .where('user_id', isEqualTo: userId)
          .snapshots()
          .listen(
            (snapshot) {
              if (isInitial) {
                isInitial = false;
                return;
              }

              for (final change in snapshot.docChanges) {
                if (change.type == DocumentChangeType.added) {
                  final data = change.doc.data() ?? {};
                  final isRead = data['is_read'] == true;
                  if (!isRead) {
                    _triggerNotificationAlert(data);
                  }
                }
              }
            },
            onError: (err) {
              debugPrint('Realtime notifications stream error: $err');
            },
          );

      debugPrint('RealtimeNotificationService: Subscribed for user $userId via Firestore');
    } catch (e) {
      debugPrint('Error starting RealtimeNotificationService: $e');
    }
  }

  void stopListening() {
    _dbNotificationStream?.cancel();
    _dbNotificationStream = null;
  }

  void _triggerNotificationAlert(Map<String, dynamic> notif) {
    final String title = (notif['title'] ?? 'പുതിയ അറിയിപ്പ്').toString();
    final String body = (notif['body'] ?? notif['message'] ?? '').toString();
    final String type = (notif['type'] ?? 'general').toString().toLowerCase();

    // Sound & Vibration
    HapticHelper.heavyImpact();
    HapticFeedback.vibrate();

    try {
      _audioPlayer.stop();
      _audioPlayer
          .play(AssetSource('sounds/general_notification.wav'))
          .catchError((_) {});
    } catch (_) {}

    // Show Floating Toast Banner
    if (type.contains('approval') || type.contains('approved')) {
      AppToast.showSuccess(title, body);
    } else if (type.contains('reject')) {
      AppToast.showError(title, body);
    } else if (type.contains('match')) {
      AppToast.showSuccess('🎉 $title', body);
    } else {
      AppToast.showInfo(title, body);
    }

    // Trigger Local System Notification with max vibration pattern [0, 250, 250, 250]
    NotificationManager.showNotification(
      title: title,
      body: body,
      type: type,
      soundName: 'general_notification',
    );
  }

  void dispose() {
    stopListening();
    _audioPlayer.dispose();
  }
}
