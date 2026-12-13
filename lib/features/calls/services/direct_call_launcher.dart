import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/unlocked_contacts_provider.dart';
import '../../../core/services/call_service.dart';
import '../secure_audio_call_screen.dart';
import '../services/call_entitlement_service.dart';
import '../services/daily_call_limit_service.dart';
import '../widgets/call_upgrade_prompt_dialog.dart';

/// Launches 1-to-1 calls after enforcing Paid Call Access, Daily 5-Minute Limit,
/// hidden real phone numbers, and generated session IDs in `ringing` state.
class DirectCallLauncher {
  DirectCallLauncher._();

  static Future<bool> startDirectCall({
    required BuildContext context,
    required String callerId,
    required String callerName,
    required String targetUserId,
    required String targetUserName,
    required String callType,
    UserProfile? callerProfile,
    bool isAdmin = false,
  }) async {
    UnlockedContactsProvider? unlockedProvider;
    try {
      unlockedProvider = Provider.of<UnlockedContactsProvider>(context, listen: false);
    } catch (_) {}

    final access = await CallEntitlementService.instance.verifyCallAccess(
      currentUserId: callerId,
      targetUserId: targetUserId,
      isCaller: true,
      isAdmin: isAdmin,
      unlockedProvider: unlockedProvider,
      currentProfileOverride: callerProfile,
    );
    if (!access.allowed) {
      if (context.mounted) {
        await CallUpgradePromptDialog.showPaidRequired(
          context,
          title: access.titleMl,
          message: access.messageMl,
        );
      }
      return false;
    }

    final remainingSeconds = isAdmin
        ? DailyCallLimitService.maxDailySeconds
        : await DailyCallLimitService.instance.getRemainingSecondsToday(callerId);
    if (remainingSeconds <= 0) {
      if (context.mounted) await CallUpgradePromptDialog.showDailyLimitReached(context);
      return false;
    }

    final callId = await CallService.instance.initiateCallSession(
      callerId: callerId,
      callerName: callerName,
      targetUserId: targetUserId,
      targetUserName: targetUserName,
      callType: callType,
      durationMinutes: 5,
      maxDurationSeconds: remainingSeconds,
      paidAccessVerified: true,
    );

    if (!context.mounted) return false;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SecureAudioCallScreen(
          currentUserId: callerId,
          targetUserId: targetUserId,
          targetUserName: targetUserName,
          callId: callId,
          callType: callType,
          isCaller: true,
          isAdmin: isAdmin,
          maxDurationMinutes: 5,
          maxDurationSeconds: remainingSeconds,
        ),
      ),
    );
    return true;
  }
}
