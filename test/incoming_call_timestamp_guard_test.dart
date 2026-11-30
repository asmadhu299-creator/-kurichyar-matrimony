import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/services/call_signal_guard.dart';
import 'package:kurichiyar_matrimony/features/calls/incoming_call_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    CallSignalGuard.instance.resetForTest();
  });

  test('CallSignalGuard allows only fresh ringing calls within 45s window', () {
    final now = DateTime(2026, 11, 30, 10, 0, 0);
    final fresh = {
      'status': 'ringing',
      'ringing_started_at': now.subtract(const Duration(seconds: 12)),
    };
    expect(CallSignalGuard.isCallFresh(fresh, now: now), isTrue);
    expect(CallSignalGuard.remainingActiveSeconds(fresh, now: now), 33);

    final stale = {
      'status': 'calling',
      'created_at': now.subtract(const Duration(seconds: 60)),
    };
    expect(CallSignalGuard.isCallFresh(stale, now: now), isFalse);

    final staleWithFreshUpdate = {
      'status': 'ringing',
      'created_at': now.subtract(const Duration(minutes: 10)),
      'updated_at': now.subtract(const Duration(seconds: 2)),
    };
    expect(CallSignalGuard.isCallFresh(staleWithFreshUpdate, now: now), isFalse);
    expect(CallSignalGuard.isCallFresh({'status': 'calling'}, now: now), isFalse);
    expect(CallSignalGuard.isCallFresh({'created_at': now, 'ended_at': now}, now: now), isFalse);
  });

  test('Terminal statuses and persistent handled callIds stop replays across restarts', () async {
    for (final s in ['ended', 'missed', 'no-answer', 'cancelled', 'declined', 'accepted', 'timeout']) {
      expect(CallSignalGuard.isTerminalStatus(s), isTrue);
    }
    await CallSignalGuard.instance.markHandled('call_old_999');
    expect(CallSignalGuard.instance.isHandled('call_old_999'), isTrue);

    CallSignalGuard.instance.resetForTest();
    await CallSignalGuard.instance.loadPersistedHandledIds();
    expect(CallSignalGuard.instance.isHandled('call_old_999'), isTrue);
  });

  testWidgets('IncomingCallDialog skips already handled callId without opening', (tester) async {
    await CallSignalGuard.instance.markHandled('call_handled_1');
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () => IncomingCallDialog.show(
              ctx, callId: 'call_handled_1', callerId: 'admin',
              callerName: 'അഡ്മിൻ സപ്പോർട്ട്', callType: 'webrtc_voip', currentUserId: 'u1',
            ),
            child: const Text('Check'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ഇൻകമിംഗ്'), findsNothing);
  });
}
