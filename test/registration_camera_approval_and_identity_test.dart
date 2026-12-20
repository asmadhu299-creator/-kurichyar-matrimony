import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/services/cache_first_route_resolver.dart';
import 'package:kurichiyar_matrimony/core/services/email_registration_status_eval.dart';
import 'package:kurichiyar_matrimony/core/services/registration_route_helper.dart';
import 'package:kurichiyar_matrimony/core/services/registration_session_guard.dart';
import 'package:kurichiyar_matrimony/core/services/session_identity_guard.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import 'package:kurichiyar_matrimony/core/widgets/auth_flow_helper.dart';
import 'package:kurichiyar_matrimony/features/dashboard/profile_tab.dart';
import 'package:kurichiyar_matrimony/features/registration/waiting_screen.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/step9_missing_id_dialog.dart';

class _FakeFirebaseUser extends Fake implements User {
  @override
  final String uid;
  @override
  final String? email;
  @override
  String? get phoneNumber => null;
  @override
  bool get isAnonymous => false;

  _FakeFirebaseUser({
    required this.uid,
    this.email,
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    MockData().resetAllData();
    SharedPreferences.setMockInitialValues({});
    RegistrationSessionGuard.isRegistrationWizardActive = false;
    RegistrationSessionGuard.isCameraOrPickerActive = false;
  });

  group('Admin approval strict gate (no bypass to Main Screen)', () {
    test('rejects local approval when status is pending even if stale booleans are true', () async {
      SharedPreferences.setMockInitialValues({
        'approval_status': 'pending',
        'is_approved': true,
        'isApproved': true,
        'is_registered': true,
        'registration_submitted': true,
        'approved_owner_email': 'bride@example.com',
        'auth_user_email': 'bride@example.com',
      });
      final prefs = await SharedPreferences.getInstance();

      expect(
        SessionIdentityGuard.isLocalApprovalValidForUser(
          prefs,
          uid: 'uid_1',
          email: 'bride@example.com',
        ),
        isFalse,
      );
    });

    test('rejects local approval when cached owner belongs to another user', () async {
      SharedPreferences.setMockInitialValues({
        'approval_status': 'approved',
        'is_approved': true,
        'isApproved': true,
        'approved_owner_uid': 'uid_user_a',
        'approved_owner_email': 'usera@example.com',
        'auth_user_uid': 'uid_user_a',
        'auth_user_email': 'usera@example.com',
      });
      final prefs = await SharedPreferences.getInstance();

      expect(
        SessionIdentityGuard.isLocalApprovalValidForUser(
          prefs,
          uid: 'uid_user_b',
          email: 'userb@example.com',
        ),
        isFalse,
      );
      expect(
        SessionIdentityGuard.isLocalApprovalValidForUser(
          prefs,
          uid: 'uid_user_a',
          email: 'UserA@Example.com',
        ),
        isTrue,
      );
    });

    test('markPendingSubmission wipes stale approvals cleanly', () async {
      SharedPreferences.setMockInitialValues({
        'approval_status': 'approved',
        'is_approved': true,
        'isApproved': true,
        'is_registered': true,
        'approved_owner_uid': 'old_uid',
        'approved_owner_email': 'old@example.com',
      });
      final prefs = await SharedPreferences.getInstance();

      await SessionIdentityGuard.markPendingSubmission(
        prefs,
        uid: 'new@example.com',
        email: 'new@example.com',
        phone: '9876543210',
      );

      expect(prefs.getString('approval_status'), 'pending');
      expect(prefs.getBool('is_approved'), isFalse);
      expect(prefs.getBool('isApproved'), isFalse);
      expect(prefs.getBool('is_registered'), isFalse);
      expect(prefs.getBool('registration_submitted'), isTrue);
      expect(prefs.getString('approved_owner_email'), isNull);
    });

    test('EmailRegistrationStatusEval resets stale approved prefs when server is pending', () async {
      SharedPreferences.setMockInitialValues({
        'approval_status': 'approved',
        'is_approved': true,
        'isApproved': true,
      });
      final prefs = await SharedPreferences.getInstance();

      final result = await EmailRegistrationStatusEval.evaluate(
        candidates: [
          {
            '_id': 'member@example.com',
            'email': 'member@example.com',
            'approval_status': 'pending',
            'is_approved': false,
            'is_submitted': true,
          },
        ],
        prefs: prefs,
        fallbackUid: 'member@example.com',
        fallbackEmail: 'member@example.com',
      );

      expect(result.status, 'pending');
      expect(result.isApproved, isFalse);
      expect(prefs.getBool('is_approved'), isFalse);
      expect(prefs.getString('approval_status'), 'pending');
    });

    test('AuthFlowHelper routes pending user strictly to WaitingScreen', () {
      final user = _FakeFirebaseUser(uid: 'u1', email: 'pending@example.com');
      const regResult = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'pending',
        effectiveUid: 'pending@example.com',
      );

      final dest = AuthFlowHelper.resolveDestination(
        firebaseUser: user,
        regResult: regResult,
        homePage: const Placeholder(key: Key('HOME')),
      );
      expect(dest, isA<WaitingScreen>());
    });

    test('CacheFirstRouteResolver falls back cleanly to GuestScreen when unsigned', () async {
      final dest = await CacheFirstRouteResolver.resolveInstantDestination(
        homePage: const Placeholder(key: Key('HOME')),
        guestPage: const Placeholder(key: Key('GUEST')),
      );
      expect(dest, isA<Placeholder>());
      expect((dest.key as ValueKey<String>).value, 'GUEST');
    });
  });

  group('Email-derived UID own-profile isolation (no cross-user leak)', () {
    test('matches own email-derived UID profile and rejects other members', () {
      final myProfile = UserProfile(
        id: 'asha@example.com',
        email: 'asha@example.com',
        name: 'Asha',
        age: 24,
        photoUrl: '',
        maritalStatus: MaritalStatus.first,
        gender: Gender.female,
      );
      final otherProfile = UserProfile(
        id: 'ravi@example.com',
        email: 'ravi@example.com',
        name: 'Ravi',
        age: 28,
        photoUrl: '',
        maritalStatus: MaritalStatus.first,
        gender: Gender.male,
      );

      expect(
        SessionIdentityGuard.profileMatchesIdentity(
          myProfile,
          uid: 'fb_uid_asha',
          email: 'Asha@Example.com',
        ),
        isTrue,
      );
      expect(
        SessionIdentityGuard.profileMatchesIdentity(
          otherProfile,
          uid: 'fb_uid_asha',
          email: 'asha@example.com',
        ),
        isFalse,
      );
    });

    test('MockData.syncProfileData does NOT assign another candidate as currentUser', () {
      final candidate = UserProfile(
        id: 'other@example.com',
        email: 'other@example.com',
        name: 'Stranger Candidate',
        age: 27,
        photoUrl: '',
        maritalStatus: MaritalStatus.first,
        gender: Gender.female,
      );

      MockData().syncProfileData(candidate);
      expect(MockData().currentUser, isNull);
    });

    testWidgets('ProfileTab never renders another user from MockData.profiles when currentUser is null', (tester) async {
      MockData().syncProfileData(
        UserProfile(
          id: 'wrong_person@example.com',
          email: 'wrong_person@example.com',
          name: 'Wrong Person Name',
          age: 29,
          photoUrl: '',
          maritalStatus: MaritalStatus.first,
          gender: Gender.male,
        ),
      );
      expect(MockData().currentUser, isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileTab(onLoggedOut: () {}),
        ),
      );
      await tester.pump();

      expect(find.text('Wrong Person Name'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('Registration PAN camera state guard & Step9MissingIdDialog', () {
    test('RegistrationSessionGuard suppresses auto redirects and detects active drafts/picker', () async {
      SharedPreferences.setMockInitialValues({
        'picker_pending_target': 'id',
        'registration_wizard_draft': '{"currentStep":8}',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(await RegistrationSessionGuard.hasActiveDraftOrPendingPicker(prefs), isTrue);

      RegistrationSessionGuard.isRegistrationWizardActive = true;
      expect(RegistrationSessionGuard.shouldSuppressAutoRedirect, isTrue);

      RegistrationSessionGuard.isRegistrationWizardActive = false;
      RegistrationSessionGuard.isCameraOrPickerActive = true;
      expect(RegistrationSessionGuard.shouldSuppressAutoRedirect, isTrue);
    });

    testWidgets('Step9MissingIdDialog renders without overflow on 320px width and returns camera action', (tester) async {
      MissingIdAction? selected;
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  selected = await Step9MissingIdDialog.show(context);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('തിരിച്ചറിയൽ രേഖ (PAN / Aadhaar) ആവശ്യമാണ്'), findsOneWidget);
      await tester.tap(find.text('ക്യാമറ വഴി PAN / ID എടുക്കുക'));
      await tester.pumpAndSettle();

      expect(selected, MissingIdAction.camera);
    });

    test('SessionIdentityGuard matches anonymous Email OTP session via firebase_auth_uid while isolating emails', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await RegistrationRouteHelper.persistWebSession(
        uid: 'otp.user@example.com',
        email: 'OTP.User@example.com',
        authUid: 'anon_auth_uid_77',
        status: 'pending',
        isSubmitted: true,
      );

      expect(prefs.getString('auth_user_id'), 'otp.user@example.com');
      expect(prefs.getString('pending_user_id'), 'otp.user@example.com');
      expect(prefs.getString('firebase_auth_uid'), 'anon_auth_uid_77');

      // Reload with anonymous Firebase user (uid=anon_auth_uid_77, email=null)
      expect(
        SessionIdentityGuard.matchesCachedOwner(
          prefs,
          uid: 'anon_auth_uid_77',
          email: null,
        ),
        isTrue,
      );

      // Different user's email or Auth UID is strictly blocked
      expect(
        SessionIdentityGuard.matchesCachedOwner(
          prefs,
          uid: 'anon_auth_uid_77',
          email: 'stranger@example.com',
        ),
        isFalse,
      );
      expect(
        SessionIdentityGuard.matchesCachedOwner(
          prefs,
          uid: 'different_anon_uid',
          email: null,
        ),
        isFalse,
      );
    });
  });
}
