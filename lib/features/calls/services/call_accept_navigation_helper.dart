import 'package:flutter/material.dart';
import '../../../core/services/call_service.dart';
import '../secure_audio_call_screen.dart';
import 'call_entitlement_service.dart';
import 'daily_call_limit_service.dart';

/// Shared receiver-side Accept helper enforcing Paid/Authorized session,
/// Daily 5-Minute Limit, and Accept-Before-Connect state validation.
class CallAcceptNavigationHelper {
  CallAcceptNavigationHelper._();

  static Future<bool> acceptAndOpenCall({
    required NavigatorState navigator,
    required String callId,
    required String callerId,
    required String callerName,
    required String callType,
    required String currentUserId,
  }) async {
    final uid = currentUserId.trim();
    final remainingSeconds = await DailyCallLimitService.instance.getRemainingSecondsToday(uid);
    if (remainingSeconds <= 0) {
      await CallService.instance.rejectCallSession(callId, uid);
      _showNotice(navigator.context, DailyCallLimitService.limitReachedMessageMl, Colors.deepOrange);
      return false;
    }

    final access = await CallEntitlementService.instance.verifyCallAccess(
      currentUserId: uid,
      targetUserId: callerId,
      isCaller: false,
      callId: callId,
    );
    if (!access.allowed) {
      await CallService.instance.rejectCallSession(callId, uid);
      _showNotice(navigator.context, access.messageMl, Colors.orange.shade800);
      return false;
    }

    final accepted = await CallService.instance.acceptCallSession(callId, uid);
    if (!accepted) {
      _showNotice(navigator.context, 'കോൾ ഇതിനകം റദ്ദാക്കപ്പെട്ടിരിക്കുന്നു (Call ended).', Colors.orange);
      return false;
    }

    navigator.push(
      MaterialPageRoute(
        builder: (_) => SecureAudioCallScreen(
          currentUserId: uid,
          targetUserId: callerId,
          targetUserName: callerName,
          callId: callId,
          callType: callType,
          isCaller: false,
          maxDurationMinutes: 5,
          maxDurationSeconds: remainingSeconds,
        ),
      ),
    );
    return true;
  }

  static void _showNotice(BuildContext context, String message, Color color) {
    if (!context.mounted) return;
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: color, duration: const Duration(seconds: 3)),
      );
    } catch (_) {}
  }
}
