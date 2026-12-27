import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/services/verified_entitlement_registry.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/services/call_privacy_guard_service.dart';
import 'package:kurichiyar_matrimony/core/services/call_session_signaling_helper.dart';
import 'package:kurichiyar_matrimony/features/calls/controllers/secure_call_controller.dart';
import 'package:kurichiyar_matrimony/features/calls/sdk/call_sdk_config.dart';
import 'package:kurichiyar_matrimony/features/calls/sdk/call_transport.dart';
import 'package:kurichiyar_matrimony/features/calls/services/call_entitlement_service.dart';
import 'package:kurichiyar_matrimony/features/calls/services/daily_call_limit_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTransport implements CallTransport {
  bool connectCalled = false;
  bool muted = false;
  bool disposed = false;

  @override
  String get engineLabel => 'Test Transport';

  @override
  bool get isLiveMediaActive => connectCalled && !disposed;

  @override
  Future<void> connect({
    required String sessionId,
    required String localUserId,
    required bool isVideo,
    required bool startMuted,
    required bool startSpeaker,
    required CallTransportCallbacks callbacks,
  }) async {
    connectCalled = true;
    muted = startMuted;
  }

  @override
  Future<void> setMuted(bool muted) async => this.muted = muted;

  @override
  Future<void> setSpeaker(bool enabled) async {}

  @override
  Future<void> setCameraOff(bool off) async {}

  @override
  Future<void> switchCamera() async {}

  @override
  Widget? buildRemoteVideoView(String sessionId) => null;

  @override
  Widget? buildLocalVideoPreview() => null;

  @override
  Future<void> dispose() async => disposed = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('CallPrivacyPatterns detects phone digits, Malayalam digits, and social handles', () {
    expect(CallPrivacyPatterns.detect('Call me at 9876543210')?.category, 'phone');
    expect(CallPrivacyPatterns.detect('എന്റെ നമ്പർ ഒൻപത് എട്ട് ഏഴ് ആറ് അഞ്ച്')?.category, 'phone');
    expect(CallPrivacyPatterns.detect('൯ ൮ ൭ ൬ ൫')?.category, 'phone');
    expect(CallPrivacyPatterns.detect('My number is ൯൮൭൬൫'), isNotNull);
    expect(CallPrivacyPatterns.detect('Ping me on Instagram ID')?.category, 'social_media');
    expect(CallPrivacyPatterns.detect('എന്റെ വാട്സാപ്പ് നമ്പർ തരാം')?.category, isNotNull);
    expect(CallPrivacyPatterns.detect('സുഖമാണോ വീട്ടിൽ എല്ലാവർക്കും?'), isNull);
  });

  test('Phone masking hides real numbers from display names and room IDs', () {
    expect(CallPrivacyPatterns.redactPhoneFromName('+91 9876543210'), 'Kurichiyar Member');
    expect(CallPrivacyPatterns.redactPhoneFromName('Anjali Mananthavady'), 'Anjali Mananthavady');
    final roomId = CallSessionSignalingHelper.buildGeneratedRoomId('u1', 'u2', 'call_abc');
    expect(roomId.startsWith('km_'), isTrue);
    expect(roomId.contains('9876543210'), isFalse);
  });

  test('CallPrivacyGuardService triggers idempotently without crashing when handler throws', () async {
    final guard = CallPrivacyGuardService.instance;
    var triggerCount = 0;
    await guard.startMonitoring(
      callId: 'test_call_1',
      onViolation: (_) async {
        triggerCount++;
        throw StateError('Simulated UI error');
      },
    );
    await guard.evaluateTranscript('Whatsapp me please');
    await guard.evaluateTranscript('9876543210');
    expect(triggerCount, 1);
    expect(guard.hasTriggered, isTrue);
  });

  test('CallEntitlementService enforces paid plan and rejects free or expired profiles', () {
    final freeUser = UserProfile.guest().copyWith(id: 'u_free', planTier: 'free', subscriptionTier: SubscriptionTier.free);
    final paidUser = UserProfile.guest().copyWith(
      id: 'u_paid',
      email: 'paid@example.com',
      planTier: 'tier2',
      subscriptionTier: SubscriptionTier.tier2,
      subscriptionEndDate: DateTime.now().add(const Duration(days: 15)),
    );
    final expiredUser = paidUser.copyWith(subscriptionEndDate: DateTime.now().subtract(const Duration(days: 1)));

    expect(CallEntitlementService.isPaidProfile(freeUser), isFalse);
    // Local plan fields cannot grant paid access without server verification.
    VerifiedEntitlementRegistry.clearAll();
    expect(CallEntitlementService.isPaidProfile(paidUser), isFalse);
    VerifiedEntitlementRegistry.setVerifiedActive(
      paidUser.email, DateTime.now().add(const Duration(days: 15)));
    expect(CallEntitlementService.isPaidProfile(paidUser), isTrue);
    VerifiedEntitlementRegistry.setVerifiedActive(
      expiredUser.email, DateTime.now().subtract(const Duration(days: 1)));
    expect(CallEntitlementService.isPaidProfile(expiredUser), isFalse);
    VerifiedEntitlementRegistry.clearAll();
  });

  test('DailyCallLimitService enforces 300s daily cap and resets across calendar dates', () async {
    SharedPreferences.setMockInitialValues({});
    final svc = DailyCallLimitService.instance;
    final day1 = DateTime(2026, 12, 13, 14, 0);
    final day2 = DateTime(2026, 12, 14, 8, 0);

    expect(await svc.getRemainingSecondsToday('u_limit', now: day1, checkRemote: false), 300);
    await svc.recordElapsedSeconds('u_limit', 180, now: day1);
    expect(await svc.getRemainingSecondsToday('u_limit', now: day1, checkRemote: false), 120);
    await svc.recordElapsedSeconds('u_limit', 200, now: day1);
    expect(await svc.getRemainingSecondsToday('u_limit', now: day1, checkRemote: false), 0);
    expect(await svc.getRemainingSecondsToday('u_limit', now: day2, checkRemote: false), 300);
  });

  test('CallTransportFactory falls back safely before live credentials exist', () {
    final transport = CallTransportFactory.create(const CallSdkConfig(backend: CallSdkBackend.oneHundredMs));
    expect(transport.engineLabel, contains('100ms'));
  });

  test('SecureCallController enforces Accept-Before-Connect and Privacy Guard auto-mute + end', () async {
    SharedPreferences.setMockInitialValues({});
    final transport = _FakeTransport();
    final ctrl = SecureCallController(
      currentUserId: 'caller_1',
      targetUserId: 'target_2',
      targetUserName: '9876543210',
      callId: 'c_paid_1',
      callType: 'audio',
      isCaller: true,
      isAdmin: false,
      maxSeconds: 300,
      enableNativeAudio: false,
      transport: transport,
    );

    ctrl.init(attachRemoteSignaling: false);
    expect(ctrl.displayName, 'Kurichiyar Member');
    expect(ctrl.isRinging, isTrue);
    expect(transport.connectCalled, isFalse);

    await ctrl.acceptAndConnect();
    expect(ctrl.isConnected, isTrue);
    expect(transport.connectCalled, isTrue);

    await ctrl.evaluateTranscript('My number is 9876543210');
    expect(transport.muted, isTrue);
    expect(ctrl.isEnded, isTrue);
    expect(ctrl.privacyAlert, isNotEmpty);
    ctrl.dispose();
  });
}
