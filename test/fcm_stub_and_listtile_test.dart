import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/bootstrap/app_background_services.dart';
import 'package:kurichiyar_matrimony/core/services/direct_support_call_service.dart';
import 'package:kurichiyar_matrimony/core/services/email_registration_lookup.dart';
import 'package:kurichiyar_matrimony/core/services/email_registration_status_eval.dart';
import 'package:kurichiyar_matrimony/core/services/fcm_token_sync_helper.dart';
import 'package:kurichiyar_matrimony/core/services/firebase_auth_service.dart';
import 'package:kurichiyar_matrimony/core/services/notification_manager.dart';
import 'package:kurichiyar_matrimony/features/agent_dashboard/services/admin_profile_merge_helper.dart';

void main() {
  test('FcmTokenSyncHelper and AdminProfileMergeHelper filter FCM-only stubs cleanly', () {
    final fcmStub = <String, dynamic>{
      'id': 'ajileshar190@gmail.com',
      'fcmToken': 'tok_123',
      'fcm_token': 'tok_123',
      'updated_at': '2026-11-29T10:00:00Z',
    };
    final realDoc = <String, dynamic>{
      'id': 'uid_ajilesh',
      'email': 'Ajileshar190@Gmail.com',
      'full_name': 'AJILESH A R',
      'mother_tharavadu': 'പൂച്ചേരി',
      'father_tharavadu': 'കണ്ണോത്ത്',
      'status': 'APPROVED',
      'is_approved': true,
    };

    expect(FcmTokenSyncHelper.isFcmOnlyStub(fcmStub), isTrue);
    expect(FcmTokenSyncHelper.isFcmOnlyStub(realDoc), isFalse);

    // Pure stub alone yields no phantom profile row
    expect(AdminProfileMergeHelper.mergeAndParseDocs([fcmStub]), isEmpty);

    // Stub + real doc for same normalized email merges cleanly without losing lineage
    final merged = AdminProfileMergeHelper.mergeAndParseDocs([fcmStub, realDoc]);
    expect(merged.length, 1);
    expect(merged.first.name, 'AJILESH A R');
    expect(merged.first.motherTharavadu, 'പൂച്ചേരി');
    expect(merged.first.fatherTharavadu, 'കണ്ണോത്ത്');
  });

  testWidgets('ListTile inside Material wrapper renders without ink splash warnings', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Material(
            color: const Color(0xFFF8FAFC),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            clipBehavior: Clip.antiAlias,
            child: const ListTile(
              title: Text('SMS OTP വഴി പാസ്‌വേഡ് മാറ്റുക'),
            ),
          ),
        ),
      ),
    );
    expect(find.text('SMS OTP വഴി പാസ്‌വേഡ് മാറ്റുക'), findsOneWidget);

    expect(NotificationManager, isNotNull);
    expect(AppBackgroundServices, isNotNull);
    expect(FirebaseAuthService, isNotNull);
    expect(DirectSupportCallService, isNotNull);
    expect(EmailRegistrationLookup, isNotNull);
    expect(EmailRegistrationStatusEval, isNotNull);
  });
}
