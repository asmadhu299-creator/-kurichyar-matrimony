import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/services/call_service.dart';
import 'package:kurichiyar_matrimony/core/services/notification_center_service.dart';
import 'package:kurichiyar_matrimony/core/services/notification_match_helper.dart';
import 'package:kurichiyar_matrimony/core/services/support_unread_service.dart';
import 'package:kurichiyar_matrimony/features/calls/incoming_call_dialog.dart';
import 'package:kurichiyar_matrimony/features/calls/webrtc_callee_session.dart';
import 'package:kurichiyar_matrimony/features/calls/webrtc_ice_helper.dart';
import 'package:kurichiyar_matrimony/features/calls/webrtc_incoming_call_screen.dart';
import 'package:kurichiyar_matrimony/features/dashboard/services/dashboard_startup_helper.dart';
import 'package:kurichiyar_matrimony/features/notifications/admin_realtime_alert_helper.dart';
import 'package:kurichiyar_matrimony/features/notifications/notification_center_screen.dart';
import 'package:kurichiyar_matrimony/features/support/user_support_chat_screen.dart';
import 'package:kurichiyar_matrimony/features/verification/verification_call_listener.dart';
import 'package:kurichiyar_matrimony/widgets/support/chat_message_bubble.dart';
import 'package:kurichiyar_matrimony/widgets/support/chat_message_media.dart';

void main() {
  test('NotificationMatchHelper matches user by UID, target_ids, or normalized email', () {
    final myTargets = {'uid_madhu', 'madhu.user@example.com'};

    expect(
      NotificationMatchHelper.matchesTargetIds({'email': '  Madhu.User@Example.COM '}, myTargets),
      isTrue,
    );
    expect(
      NotificationMatchHelper.matchesTargetIds({'user_id': 'uid_madhu'}, myTargets),
      isTrue,
    );
    expect(
      NotificationMatchHelper.matchesTargetIds({'target_ids': ['other', 'uid_madhu']}, myTargets),
      isTrue,
    );
    expect(
      NotificationMatchHelper.matchesTargetIds({
        'user_id': 'other_uid',
        'email': 'other@example.com',
      }, myTargets),
      isFalse,
    );
  });

  test('ChatMessageMedia, WebRtcIceHelper, and modified screens compile cleanly', () {
    expect(
      ChatMessageMedia.extractImageUrl({'image_url': 'https://example.com/a.jpg'}),
      'https://example.com/a.jpg',
    );
    expect(
      ChatMessageMedia.extractImageUrl({'photo_url': 'https://example.com/b.jpg'}),
      'https://example.com/b.jpg',
    );
    final ans = WebRtcIceHelper.buildAnswerPayload('v=0\r\nm=audio 9');
    expect(ans['status'], 'accepted');
    expect((ans['answer'] as Map)['type'], 'answer');

    expect(VerificationCallListener, isNotNull);
    expect(WebRtcIncomingCallScreen, isNotNull);
    expect(WebRtcCalleeSession, isNotNull);
    expect(IncomingCallDialog, isNotNull);
    expect(CallService, isNotNull);
    expect(SupportUnreadService, isNotNull);
    expect(NotificationCenterService, isNotNull);
    expect(NotificationCenterScreen, isNotNull);
    expect(AdminRealtimeAlertHelper, isNotNull);
    expect(DashboardStartupHelper, isNotNull);
    expect(UserSupportChatScreen, isNotNull);
    expect(ChatMessageBubble, isNotNull);
  });
}
