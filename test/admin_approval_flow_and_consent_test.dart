import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/app/app_routes.dart';
import 'package:kurichiyar_matrimony/core/backend/canonical_admin_queue_repository.dart';
import 'package:kurichiyar_matrimony/core/backend/canonical_identity.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/routes/app_routes.dart';
import 'package:kurichiyar_matrimony/core/services/email_registration_status_eval.dart';
import 'package:kurichiyar_matrimony/core/services/profile_email_lookup_helper.dart';
import 'package:kurichiyar_matrimony/core/services/notification_manager.dart';
import 'package:kurichiyar_matrimony/core/services/registration_route_helper.dart';
import 'package:kurichiyar_matrimony/core/services/session_identity_guard.dart';
import 'package:kurichiyar_matrimony/core/widgets/auth_flow_helper.dart';
import 'package:kurichiyar_matrimony/core/widgets/auth_wrapper.dart';
import 'package:kurichiyar_matrimony/features/agent_dashboard/profile_review_card.dart';
import 'package:kurichiyar_matrimony/features/agent_dashboard/services/admin_profile_filter_helper.dart';
import 'package:kurichiyar_matrimony/features/agent_dashboard/services/admin_profile_merge_helper.dart';
import 'package:kurichiyar_matrimony/features/profile_detail/widgets/profile_header_widget.dart'
    as detail_header;
import 'package:kurichiyar_matrimony/features/registration/services/waiting_consent_persistence_service.dart';
import 'package:kurichiyar_matrimony/features/registration/waiting_screen.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/waiting_consent_notice_card.dart';

class _MockUser extends Fake implements User {
  @override
  final String uid;
  @override
  final String? email;
  @override
  String? get phoneNumber => null;

  _MockUser({required this.uid, this.email});
}

class _DummyBuildContext extends Fake implements BuildContext {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Waiting Screen Consent & Strict Admin Approval Gate', () {
    testWidgets(
      'Ticking consent saves timestamp + email-derived UID, hides card, and STILL blocks Main Screen without Admin approval',
      (tester) async {
        const emailUid = 'new.applicant@example.com';
        SharedPreferences.setMockInitialValues({
          'approval_status': 'pending',
          'is_approved': false,
          'isApproved': false,
          'registration_submitted': true,
          'pending_user_email': emailUid,
          'pending_user_id': emailUid,
        });

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: WaitingConsentNoticeCard(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
            find.byKey(const ValueKey('waiting_consent_card')), findsOneWidget);

        await tester
            .tap(find.byKey(const ValueKey('waiting_consent_checkbox')));
        await tester.pumpAndSettle();

        // Card collapses smoothly on tick
        expect(
            find.byKey(const ValueKey('waiting_consent_card')), findsNothing);

        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getBool(
            WaitingConsentPersistenceService.scopedDismissKey(
              WaitingConsentPersistenceService.defaultBaseKey,
              emailUid,
            ),
          ),
          isTrue,
        );
        final savedTs = prefs.getString(
          WaitingConsentPersistenceService.scopedTimestampKey(
            WaitingConsentPersistenceService.defaultBaseKey,
            emailUid,
          ),
        );
        expect(savedTs, isNotNull);
        expect(DateTime.tryParse(savedTs!), isNotNull);
        expect(prefs.getString('waiting_platform_consent_uid'), emailUid);

        // Strictly STILL blocked from entering Main Screen until Admin approves
        expect(
          SessionIdentityGuard.isLocalApprovalValidForUser(
            prefs,
            uid: emailUid,
            email: emailUid,
          ),
          isFalse,
        );
        final destBeforeAdminApproval = AuthFlowHelper.resolveDestination(
          firebaseUser: _MockUser(uid: 'fb_uid_1', email: emailUid),
          regResult: const UserRegistrationResult(
            isRegistered: true,
            category: RegisteredCategory.matrimonial,
            status: 'pending',
            effectiveUid: emailUid,
          ),
          homePage: const Placeholder(key: Key('MAIN_HOME')),
        );
        expect(destBeforeAdminApproval, isA<WaitingScreen>());
      },
    );

    test(
        'ProfileEmailLookupHelper and EmailRegistrationStatusEval block Main Screen until Admin approves',
        () async {
      expect(
        ProfileEmailLookupHelper.isApprovedMap({
          'approval_status': 'pending',
          'screenMode': 'main',
          'is_verified': true,
          'verified': true,
        }),
        isFalse,
      );
      expect(
        ProfileEmailLookupHelper.isApprovedMap({
          'is_approved': false,
          'verified': true,
          'status': 'completed',
        }),
        isFalse,
      );

      final prefs = await SharedPreferences.getInstance();
      final res = await EmailRegistrationStatusEval.evaluate(
        candidates: [
          {
            '_id': 'applicant@example.com',
            '_col': 'kurichiyar_profiles',
            'email': 'applicant@example.com',
            'approval_status': 'pending',
            'is_approved': false,
            'is_submitted': true,
          },
          {
            '_id': 'applicant@example.com',
            '_col': 'email_lookup',
            'email': 'applicant@example.com',
            'is_approved': true,
          },
        ],
        prefs: prefs,
        fallbackUid: 'applicant@example.com',
        fallbackEmail: 'applicant@example.com',
      );
      expect(res.status, 'pending');
      expect(res.isApproved, isFalse);

      final routes = buildAppRoutes();
      final legacyRoutes = buildKurichiyarRoutes();
      expect(routes.containsKey('/waiting'), isTrue);
      expect(routes['/dashboard'], isNotNull);
      expect(
          AuthFlowHelper.resolveDestination(
            firebaseUser:
                _MockUser(uid: 'u_pending', email: 'applicant@example.com'),
            regResult: res,
          ),
          isA<WaitingScreen>());
      final ctx = _DummyBuildContext();
      expect(routes['/dashboard']!(ctx), isA<AuthWrapper>());
      expect(routes['/waiting']!(ctx), isA<WaitingScreen>());
      expect(routes['/verification_pending']!(ctx), isA<WaitingScreen>());
      expect(legacyRoutes['/dashboard']!(ctx), isA<AuthWrapper>());
      expect(legacyRoutes['/waiting']!(ctx), isA<WaitingScreen>());
      expect(legacyRoutes['/verification_pending']!(ctx), isA<WaitingScreen>());
    });

    test('Approval status alone cannot unlock Main Screen', () {
      const emailUid = 'approved.user@example.com';
      final destAfterAdminApproval = AuthFlowHelper.resolveDestination(
        firebaseUser: _MockUser(uid: 'fb_uid_2', email: emailUid),
        regResult: const UserRegistrationResult(
          isRegistered: true,
          category: RegisteredCategory.matrimonial,
          status: 'approved',
          effectiveUid: emailUid,
        ),
        homePage: const Placeholder(key: Key('MAIN_HOME')),
      );
      expect(destAfterAdminApproval, isA<WaitingScreen>());
    });

    testWidgets(
      'WaitingScreen renders immediately for cached pending user without stuck spinner and dismisses consent card on tick',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'approval_status': 'pending',
          'registration_submitted': true,
          'is_pending': true,
          'is_approved': false,
          'pending_user_email': 'fast.waiting@example.com',
          'pending_user_id': 'fast.waiting@example.com',
        });

        await tester.pumpWidget(const MaterialApp(home: WaitingScreen()));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(WaitingScreen), findsOneWidget);
        expect(
            find.byKey(const ValueKey('waiting_consent_card')), findsOneWidget);

        // Stream wait indicator clears automatically after 1.2s even if backend hasn't emitted yet
        await tester.pump(const Duration(milliseconds: 1300));
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });

  group('Admin Pending Queue Merge & Filter Integrity', () {
    test(
        'New pending registration with email-derived UID reaches Admin pending queue even with legacy lookup stub',
        () {
      final rawDocs = <Map<String, dynamic>>[
        {
          'id': 'auth_uid_99',
          'auth_uid': 'auth_uid_99',
          'email_uid': 'sreelakshmi@example.com',
          'email': 'sreelakshmi@example.com',
          'name': 'Sreelakshmi K',
          'age': 24,
          'gender': 'female',
          'phone': '9876543210',
          'photo_url': 'https://example.com/photo.jpg',
          'id_document_url': 'https://example.com/id.jpg',
          'status': 'PENDING',
          'approval_status': 'pending',
          'registration_status': 'ADMINREVIEW',
          'is_approved': false,
          'is_submitted': true,
          'waiting_consent_accepted': true,
        },
        // Stale email_lookup stub must not hide real pending profile
        {
          'id': 'sreelakshmi@example.com',
          'email': 'sreelakshmi@example.com',
          'uid': 'auth_uid_99',
          'is_approved': true,
        },
      ];

      final parsed = AdminProfileMergeHelper.mergeAndParseDocs(rawDocs);
      expect(parsed.length, 1);
      final profile = parsed.first;
      expect(profile.isApproved, isFalse);

      final visibleToAdmin = AdminProfileFilterHelper.matchesFilter(
        profile,
        isAdmin: true,
        forwardedOnly: false,
      );
      expect(visibleToAdmin, isTrue);
    });

    test('Approved profile leaves Admin pending queue', () {
      final rawDocs = <Map<String, dynamic>>[
        {
          'id': 'approved@example.com',
          'email': 'approved@example.com',
          'name': 'Arjun M',
          'age': 28,
          'gender': 'male',
          'status': 'APPROVED',
          'approval_status': 'approved',
          'is_approved': true,
          'isApproved': true,
        },
      ];
      final parsed = AdminProfileMergeHelper.mergeAndParseDocs(rawDocs);
      expect(parsed.length, 1);
      expect(parsed.first.isApproved, isTrue);
      expect(
        AdminProfileFilterHelper.matchesFilter(
          parsed.first,
          isAdmin: true,
          forwardedOnly: false,
        ),
        isFalse,
      );
    });

    test('FCM dispatch resolves legacy channel IDs to canonical channels', () {
      expect(
        NotificationManager.resolveDispatchChannelId(
          'new_registration',
          'high_importance_channel_v2',
        ),
        'kym_ch_profile_approval',
      );
      expect(
        NotificationManager.resolveDispatchChannelId(
          'new_match',
          'kurichiyar_matches_channel_v2',
        ),
        'kym_ch_match_ready',
      );
      expect(
        NotificationManager.resolveDispatchChannelId(
          'chat',
          'kurichiyar_chat_channel_v2',
        ),
        'kym_ch_chat_messages',
      );
    });

    test(
        'CanonicalIdentity enforces email-derived UID and blocks cross-user matching',
        () {
      expect(
        CanonicalIdentity.resolveEmailUid(
          email: ' Applicant@Example.com ',
          fallbackUid: 'fb_auth_123',
        ),
        'applicant@example.com',
      );
      expect(
        CanonicalIdentity.resolveEmailUid(
          email: '9876543210@auth.kurichiyar.com',
          fallbackUid: 'fb_auth_123',
        ),
        'fb_auth_123',
      );
      expect(
        CanonicalIdentity.matchesMap(
          {'id': 'other@example.com', 'email': 'other@example.com'},
          uid: 'fb_auth_123',
          email: 'applicant@example.com',
        ),
        isFalse,
      );
      final merged = CanonicalAdminQueueRepository.mergeAndParseDocs([
        {
          '_col': 'kurichiyar_profiles',
          '_docId': 'fb_auth_44',
          'name': 'Deepa K',
          'age': 25,
          'gender': 'female',
          'is_approved': false,
          'approval_status': 'pending',
          'status': 'PENDING',
        },
        {
          '_col': 'email_lookup',
          '_docId': 'deepa@example.com',
          'uid': 'fb_auth_44',
          'email': 'deepa@example.com',
          'is_approved': true,
        },
      ], uidToEmail: {
        'fb_auth_44': 'deepa@example.com'
      });
      expect(merged.length, 1);
      expect(merged.first.id, 'deepa@example.com');
      expect(merged.first.email, 'deepa@example.com');
      expect(merged.first.isApproved, isFalse);
      expect(
        merged.first.rawProfileData?['email_uid'],
        'deepa@example.com',
      );
      expect(
        merged.first.rawProfileData?['auth_uid'],
        'fb_auth_44',
      );
    });

    test(
        'UserProfile.fromMap enforces normalized email ID and preserves auth_uid metadata without leaks',
        () {
      final parsed = UserProfile.fromMap({
        'id': 'fb_random_999',
        'uid': 'fb_random_999',
        'email': 'Bride.One@Example.com',
        'name': 'Kavya Nair',
        'age': 24,
        'gender': 'female',
      });
      expect(parsed.id, 'bride.one@example.com');
      expect(parsed.email, 'bride.one@example.com');
      expect(parsed.rawProfileData?['id'], 'bride.one@example.com');
      expect(parsed.rawProfileData?['email_uid'], 'bride.one@example.com');
      expect(parsed.rawProfileData?['auth_uid'], 'fb_random_999');

      final phoneOnly = UserProfile.fromMap({
        'id': 'phone_user_12',
        'email': '9876543210@phone.kurichiyar.com',
        'name': 'Rajan',
        'age': 29,
        'gender': 'male',
      });
      expect(phoneOnly.id, 'phone_user_12');
    });

    test(
        'EmailRegistrationStatusEval enforces canonical email effectiveUid over random _id',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final pendingRes = await EmailRegistrationStatusEval.evaluate(
        candidates: [
          {
            '_id': 'anon_uid_55',
            '_col': 'kurichiyar_profiles',
            'email': 'Anu.Menon@Example.com',
            'is_submitted': true,
            'is_approved': false,
            'approval_status': 'pending',
          },
        ],
        prefs: prefs,
        fallbackUid: 'anon_uid_55',
        fallbackEmail: 'Anu.Menon@Example.com',
      );

      expect(pendingRes.effectiveUid, 'anu.menon@example.com');
      expect(pendingRes.isPending, isTrue);
      expect(prefs.getString('pending_user_id'), 'anu.menon@example.com');
      expect(prefs.getString('auth_user_id'), 'anu.menon@example.com');

      final approvedRes = await EmailRegistrationStatusEval.evaluate(
        candidates: [
          {
            '_id': 'anon_uid_55',
            '_col': 'kurichiyar_profiles',
            'email': 'Anu.Menon@Example.com',
            'is_approved': true,
            'approval_status': 'approved',
            'status': 'APPROVED',
          },
        ],
        prefs: prefs,
        fallbackUid: 'anon_uid_55',
        fallbackEmail: 'Anu.Menon@Example.com',
      );

      expect(approvedRes.effectiveUid, 'anu.menon@example.com');
      expect(approvedRes.isApproved, isTrue);
      expect(prefs.getString('approved_owner_uid'), 'anu.menon@example.com');
    });

    testWidgets(
        'ProfileReviewCard and ProfileHeaderWidget display canonical email ID cleanly at 320px width',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final profile = UserProfile.fromMap({
        'id': 'random_auth_uid_777',
        'email': 'Very.Long.Applicant.Name@Example.com',
        'name': 'Meera Krishnan',
        'age': 25,
        'gender': 'female',
        'approval_status': 'pending',
        'status': 'PENDING',
      });

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: MaterialApp(
            home: ProfileReviewCard(profile: profile),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('very.long.applicant.name@example.com'), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: detail_header.ProfileHeaderWidget(
                  profile: profile,
                  me: null,
                  isShortlisted: false,
                  onToggleShortlist: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.text('Profile ID: very.long.applicant.name@example.com'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
