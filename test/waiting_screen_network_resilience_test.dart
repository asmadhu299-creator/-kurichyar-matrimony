// ignore_for_file: subtype_of_sealed_class
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/backend/canonical_identity.dart';
import 'package:kurichiyar_matrimony/core/services/cache_first_route_resolver.dart';
import 'package:kurichiyar_matrimony/core/services/email_registration_lookup.dart';
import 'package:kurichiyar_matrimony/core/services/email_registration_status_eval.dart';
import 'package:kurichiyar_matrimony/core/services/main_screen_access_guard.dart';
import 'package:kurichiyar_matrimony/core/services/network_error_classifier.dart';
import 'package:kurichiyar_matrimony/core/services/registration_route_helper.dart';
import 'package:kurichiyar_matrimony/core/services/session_identity_guard.dart';
import 'package:kurichiyar_matrimony/core/widgets/auth_flow_helper.dart';
import 'package:kurichiyar_matrimony/core/widgets/auth_flow_wrapper.dart';
import 'package:kurichiyar_matrimony/core/widgets/auth_wrapper.dart';
import 'package:kurichiyar_matrimony/core/widgets/global_popup_interceptor.dart';
import 'package:kurichiyar_matrimony/core/widgets/global_security_blocker.dart';
import 'package:kurichiyar_matrimony/core/widgets/kurichiyar_matrimony_app.dart';
import 'package:kurichiyar_matrimony/features/dashboard/dashboard_shell.dart';
import 'package:kurichiyar_matrimony/features/dashboard/services/dashboard_approval_watcher.dart';
import 'package:kurichiyar_matrimony/features/registration/services/pending_status_watcher.dart';
import 'package:kurichiyar_matrimony/features/registration/services/waiting_consent_persistence_service.dart';
import 'package:kurichiyar_matrimony/features/registration/waiting_screen.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/verification_pending_screen.dart';

class _ThrowingFirestore extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) =>
      _ThrowingCollection();
}

class _ThrowingCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) => _ThrowingDoc();

  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) =>
      _ThrowingQuery();
}

class _ThrowingDoc extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([GetOptions? options]) =>
      Future.error(
        FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
          message:
              'UnknownHostException: Unable to resolve host "firestore.googleapis.com"',
        ),
      );
}

class _ThrowingQuery extends Fake implements Query<Map<String, dynamic>> {
  @override
  Query<Map<String, dynamic>> limit(int limit) => this;

  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([GetOptions? options]) =>
      Future.error(
        FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
          message:
              'UnknownHostException: Unable to resolve host "firestore.googleapis.com"',
        ),
      );
}

class _CacheOnlyFirestore extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) =>
      _CacheOnlyCollection();
}

class _CacheOnlyCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) =>
      _CacheOnlyDocRef();

  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) =>
      _CacheOnlyQuery();
}

class _CacheOnlyMetadata extends Fake implements SnapshotMetadata {
  @override
  bool get isFromCache => true;
}

class _CacheOnlyDocSnapshot extends Fake
    implements DocumentSnapshot<Map<String, dynamic>> {
  @override
  bool get exists => false;

  @override
  Map<String, dynamic>? data() => null;

  @override
  SnapshotMetadata get metadata => _CacheOnlyMetadata();
}

class _CacheOnlyQuerySnapshot extends Fake
    implements QuerySnapshot<Map<String, dynamic>> {
  @override
  List<QueryDocumentSnapshot<Map<String, dynamic>>> get docs => const [];

  @override
  SnapshotMetadata get metadata => _CacheOnlyMetadata();
}

class _CacheOnlyDocRef extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get(
          [GetOptions? options]) async =>
      _CacheOnlyDocSnapshot();
}

class _CacheOnlyQuery extends Fake implements Query<Map<String, dynamic>> {
  @override
  Query<Map<String, dynamic>> limit(int limit) => this;

  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get(
          [GetOptions? options]) async =>
      _CacheOnlyQuerySnapshot();

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) =>
      const Stream.empty();
}

class _FakeAuthUser extends Fake implements User {
  @override
  final String uid;
  @override
  final String? email;

  @override
  String? get phoneNumber => null;

  @override
  bool get isAnonymous => false;

  _FakeAuthUser({
    required this.uid,
    this.email,
  });
}

class _StaticMapDocSnapshot extends Fake
    implements DocumentSnapshot<Map<String, dynamic>> {
  final String docId;
  final Map<String, dynamic>? payload;
  _StaticMapDocSnapshot(this.docId, this.payload);

  @override
  String get id => docId;

  @override
  bool get exists => payload != null;

  @override
  Map<String, dynamic>? data() => payload;
}

class _StaticMapDocRef extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  final String docId;
  final Map<String, Map<String, dynamic>>? backingMap;
  final Stream<DocumentSnapshot<Map<String, dynamic>>>? liveStream;
  _StaticMapDocRef(this.docId, this.backingMap, [this.liveStream]);

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get(
          [GetOptions? options]) async =>
      _StaticMapDocSnapshot(docId, backingMap?[docId]);

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) =>
      liveStream ??
      Stream<DocumentSnapshot<Map<String, dynamic>>>.value(
        _StaticMapDocSnapshot(docId, backingMap?[docId]),
      );
}

class _StaticMapCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  final Map<String, Map<String, dynamic>> docsById;
  final StreamController<DocumentSnapshot<Map<String, dynamic>>>? streamCtrl;
  _StaticMapCollection(this.docsById, [this.streamCtrl]);

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) =>
      _StaticMapDocRef(
        path ?? '',
        docsById,
        streamCtrl?.stream.where((snap) => snap.id == path),
      );

  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) =>
      _CacheOnlyQuery();
}

class _StaticMapFirestore extends Fake implements FirebaseFirestore {
  final Map<String, Map<String, dynamic>> profilesById;
  final Map<String, Map<String, dynamic>> usersById;
  final StreamController<DocumentSnapshot<Map<String, dynamic>>>? streamCtrl;
  final StreamController<DocumentSnapshot<Map<String, dynamic>>>?
      usersStreamCtrl;
  _StaticMapFirestore(
    this.profilesById, {
    this.usersById = const {},
    this.streamCtrl,
    this.usersStreamCtrl,
  });

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) =>
      _StaticMapCollection(
        collectionPath == 'kurichiyar_profiles'
            ? profilesById
            : (collectionPath == 'users' ? usersById : const {}),
        collectionPath == 'kurichiyar_profiles'
            ? streamCtrl
            : (collectionPath == 'users' ? usersStreamCtrl : null),
      );
}

void main() {
  group('WaitingScreen & Network Resilience Against UnknownHostException', () {
    test(
        'NetworkErrorClassifier identifies DNS UnknownHostException and timeout errors cleanly',
        () {
      expect(
        NetworkErrorClassifier.isTransientNetworkError(
          Exception(
              'UnknownHostException: Unable to resolve host "firestore.googleapis.com"'),
        ),
        isTrue,
      );
      expect(
        NetworkErrorClassifier.isTransientNetworkError(
          TimeoutException('Timed out'),
        ),
        isTrue,
      );
      expect(
        NetworkErrorClassifier.isTransientNetworkError(
          FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
        ),
        isTrue,
      );
      expect(
        NetworkErrorClassifier.isTransientNetworkError(
          ArgumentError('invalid value'),
        ),
        isFalse,
      );
    });

    test(
        'EmailRegistrationLookup never sets serverChecked=true on UnknownHostException or cache-only misses',
        () async {
      SharedPreferences.setMockInitialValues({
        'pending_user_email': 'pending.bride@example.com',
        'pending_user_id': 'pending.bride@example.com',
        'is_pending': true,
      });
      final prefs = await SharedPreferences.getInstance();

      final errorOutcome = await EmailRegistrationLookup.resolveMatrimonial(
        db: _ThrowingFirestore(),
        prefs: prefs,
        uid: 'pending.bride@example.com',
        rawEmail: 'pending.bride@example.com',
      );
      expect(errorOutcome.result, isNull);
      expect(errorOutcome.serverChecked, isFalse);

      final cacheOnlyOutcome = await EmailRegistrationLookup.resolveMatrimonial(
        db: _CacheOnlyFirestore(),
        prefs: prefs,
        uid: 'pending.bride@example.com',
        rawEmail: 'pending.bride@example.com',
      );
      expect(cacheOnlyOutcome.result, isNull);
      expect(cacheOnlyOutcome.serverChecked, isFalse);
      // Session keys must remain preserved!
      expect(prefs.getBool('is_pending'), isTrue);
      expect(
          prefs.getString('pending_user_email'), 'pending.bride@example.com');
    });

    testWidgets(
        'WaitingScreen keeps cached session stably without flashing login-unavailable error at 320px width',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({
        'pending_user_email': 'asha.kurichiyar@example.com',
        'pending_user_id': 'asha.kurichiyar@example.com',
        'auth_user_email': 'asha.kurichiyar@example.com',
        'auth_user_id': 'asha.kurichiyar@example.com',
        'registration_submitted': true,
        'is_pending': true,
        'approval_status': 'pending',
      });

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: MaterialApp(
            routes: {
              '/home': (_) => const Scaffold(body: Text('MAIN_SCREEN')),
              '/login': (_) => const Scaffold(body: Text('LOGIN_SCREEN')),
            },
            home: const WaitingScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 1400));

      expect(find.byType(WaitingScreen), findsOneWidget);
      expect(find.textContaining('അക്കൗണ്ട് പരിശോധനയിലാണ്'), findsOneWidget);
      expect(find.textContaining('ലോഗിൻ വിവരങ്ങൾ ലഭ്യമല്ല'), findsNothing);
      expect(find.text('MAIN_SCREEN'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'WaitingScreen shows login-unavailable message ONLY when both FirebaseAuth and cached session are empty',
        (tester) async {
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(
        const MaterialApp(
          home: WaitingScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 1400));

      expect(find.textContaining('ലോഗിൻ വിവരങ്ങൾ ലഭ്യമല്ല'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test(
        'CacheFirstRouteResolver falls back safely to GuestScreen when truly unsigned',
        () async {
      SharedPreferences.setMockInitialValues({});
      final widget = await CacheFirstRouteResolver.resolveInstantDestination(
        homePage: const Placeholder(key: Key('HOME')),
        guestPage: const Placeholder(key: Key('GUEST')),
      );
      expect((widget.key as ValueKey<String>).value, 'GUEST');
    });

    test(
        'PendingStatusWatcher cleanly guards against inactive/disposed state and offline checks',
        () async {
      final watcher = PendingStatusWatcher();
      expect(watcher.isActive, isFalse);

      final result = await watcher.checkServerNow(
        uid: 'pending.bride@example.com',
        onData: (_) {},
        onApproved: () {},
        onDeleted: () {},
      );
      expect(result, isFalse);

      await watcher.start(
        uid: 'pending.bride@example.com',
        onData: (_) {},
        onApproved: () {},
        onDeleted: () {},
      );
      watcher.dispose();
      expect(watcher.isActive, isFalse);
    });

    testWidgets(
        'WaitingScreen Refresh Status preserves cached session without flashing login-unavailable error',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'pending_user_email': 'refresh.user@example.com',
        'pending_user_id': 'refresh.user@example.com',
        'registration_submitted': true,
        'is_pending': true,
      });

      await tester.pumpWidget(
        const MaterialApp(home: WaitingScreen()),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.ensureVisible(find.textContaining('Refresh Status'));
      await tester.tap(find.textContaining('Refresh Status'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(WaitingScreen), findsOneWidget);
      expect(find.textContaining('ലോഗിൻ വിവരങ്ങൾ ലഭ്യമല്ല'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'WaitingScreen & Consent Card remain steady across pumps and persist email UID on tick without entering Main Screen',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      expect(AuthFlowWrapper, isNotNull);
      expect(KurichiyarMatrimonyApp, isNotNull);
      expect(GlobalSecurityBlocker, isNotNull);
      expect(GlobalPopupInterceptor, isNotNull);

      const emailUid = 'steady.user@example.com';
      SharedPreferences.setMockInitialValues({
        'pending_user_email': emailUid,
        'pending_user_id': emailUid,
        'auth_user_email': emailUid,
        'auth_user_id': emailUid,
        'registration_submitted': true,
        'is_pending': true,
      });

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: MaterialApp(
            routes: {
              '/home': (_) => const Scaffold(body: Text('MAIN_SCREEN')),
            },
            home: const WaitingScreen(),
          ),
        ),
      );

      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }

      expect(find.text('പ്രൊഫൈൽ പരിശോധന പുരോഗമിക്കുന്നു'), findsOneWidget);
      expect(find.byKey(const ValueKey('waiting_consent_checkbox')),
          findsOneWidget);

      await tester.ensureVisible(
          find.byKey(const ValueKey('waiting_consent_checkbox')));
      await tester.tap(find.byKey(const ValueKey('waiting_consent_checkbox')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const ValueKey('waiting_consent_card')), findsNothing);
      expect(find.text('MAIN_SCREEN'), findsNothing);
      expect(find.byType(WaitingScreen), findsOneWidget);

      final loaded = await WaitingConsentPersistenceService.load(
        explicitEmailUid: emailUid,
      );
      expect(loaded.accepted, isTrue);
      expect(loaded.uid, emailUid);
      expect(loaded.timestampIso, isNotNull);
      expect(tester.takeException(), isNull);
    });

    test(
        'SessionIdentityGuard validates Email-OTP anonymous firebase_auth_uid when approved and blocks when pending',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await SessionIdentityGuard.markPendingSubmission(
        prefs,
        uid: 'anonFirebaseUid123',
        email: 'approved.member@example.com',
      );
      expect(
        SessionIdentityGuard.isLocalApprovalValidForUser(
          prefs,
          uid: 'anonFirebaseUid123',
        ),
        isFalse,
      );

      await SessionIdentityGuard.recordApprovedOwner(
        prefs,
        uid: 'anonFirebaseUid123',
        email: 'approved.member@example.com',
      );
      expect(
        SessionIdentityGuard.isLocalApprovalValidForUser(
          prefs,
          uid: 'anonFirebaseUid123',
        ),
        isTrue,
      );
      expect(
        SessionIdentityGuard.isLocalApprovalValidForUser(
          prefs,
          uid: 'differentAnonUid999',
        ),
        isFalse,
      );
    });

    test(
        'PendingStatusWatcher pause and refreshOnResume handle offline/uninitialized states safely',
        () async {
      final watcher = PendingStatusWatcher();
      watcher.pause();
      await watcher.refreshOnResume();
      expect(watcher.isActive, isFalse);

      await watcher.start(
        uid: 'resume.user@example.com',
        onData: (_) {},
        onApproved: () {},
        onDeleted: () {},
      );
      watcher.pause();
      await watcher.refreshOnResume();
      watcher.dispose();
      expect(watcher.isActive, isFalse);
    });

    testWidgets(
        'WaitingScreen recovers cleanly across AppLifecycleState paused -> hidden -> resumed without stuck loading or flicker',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      expect(AuthWrapper, isNotNull);
      expect(DashboardShell, isNotNull);
      expect(DashboardApprovalWatcher, isNotNull);

      const emailUid = 'resume.steady@example.com';
      SharedPreferences.setMockInitialValues({
        'pending_user_email': emailUid,
        'pending_user_id': emailUid,
        'auth_user_email': emailUid,
        'auth_user_id': emailUid,
        'firebase_auth_uid': 'anonResumeUid1',
        'registration_submitted': true,
        'is_pending': true,
      });

      await tester.pumpWidget(
        MaterialApp(
          routes: {
            '/home': (_) => const Scaffold(body: Text('MAIN_SCREEN')),
          },
          home: const WaitingScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(milliseconds: 50));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump(const Duration(milliseconds: 50));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(WaitingScreen), findsOneWidget);
      expect(find.textContaining('അക്കൗണ്ട് പരിശോധനയിലാണ്'), findsOneWidget);
      expect(find.textContaining('ലോഗിൻ വിവരങ്ങൾ ലഭ്യമല്ല'), findsNothing);
      expect(find.text('MAIN_SCREEN'), findsNothing);
      expect(find.byKey(const ValueKey('waiting_consent_checkbox')),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test(
        'CanonicalIdentity & EmailRegistrationStatusEval block delayed secondary/kinship/ft auto-approval when primary profile is pending',
        () async {
      expect(
        CanonicalIdentity.isApprovedMap({
          'approval_status': 'Verification Pending',
          'is_verified': true,
        }),
        isFalse,
      );
      expect(
        CanonicalIdentity.isApprovedMap({
          'status': 'pending_review',
          'approved': false,
        }),
        isFalse,
      );
      expect(
        CanonicalIdentity.isKinshipOnlyMap({
          'registration_type': 'family_tree',
          'is_approved': true,
          'status': 'approved',
        }),
        isTrue,
      );

      SharedPreferences.setMockInitialValues({
        'ft_is_registered': true,
        'pending_user_email': 'pending.user@example.com',
        'pending_user_id': 'pending.user@example.com',
      });
      final prefs = await SharedPreferences.getInstance();

      // Secondary collections & family_tree records must NOT unlock Main Screen when kurichiyar_profiles says pending.
      final evalRes = await EmailRegistrationStatusEval.evaluate(
        candidates: [
          {
            '_id': 'pending.user@example.com',
            '_col': 'kurichiyar_profiles',
            'email': 'pending.user@example.com',
            'approval_status': 'pending',
            'is_approved': false,
            'is_submitted': true,
          },
          {
            '_id': 'pending.user@example.com',
            '_col': 'users',
            'email': 'pending.user@example.com',
            'registration_type': 'family_tree',
            'is_kinship_only': true,
            'status': 'approved',
            'is_approved': true,
          },
          {
            '_id': 'pending.user@example.com',
            '_col': 'approved_emails',
            'email': 'pending.user@example.com',
            'is_approved': true,
            'status': 'approved',
          },
        ],
        prefs: prefs,
        fallbackUid: 'pending.user@example.com',
        fallbackEmail: 'pending.user@example.com',
      );
      expect(evalRes.status, 'pending');
      expect(evalRes.isApproved, isFalse);

      // Even with stale ft_is_registered, matrimonial offline check stays pending (not approved).
      final offlineRes =
          await RegistrationRouteHelper.checkUserRegistrationDetails();
      expect(offlineRes.isApproved, isFalse);
      expect(offlineRes.status, 'pending');
    });

    testWidgets(
        'WaitingScreen stays strictly on WaitingScreen past 5s without Admin approval even after ticking consent',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const emailUid = 'wait.forever@example.com';
      SharedPreferences.setMockInitialValues({
        'pending_user_email': emailUid,
        'pending_user_id': emailUid,
        'auth_user_email': emailUid,
        'auth_user_id': emailUid,
        'registration_submitted': true,
        'is_pending': true,
        'approval_status': 'pending',
      });

      await tester.pumpWidget(
        MaterialApp(
          routes: {
            '/home': (_) => const Scaffold(body: Text('MAIN_SCREEN')),
          },
          home: const WaitingScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.ensureVisible(
          find.byKey(const ValueKey('waiting_consent_checkbox')));
      await tester.tap(find.byKey(const ValueKey('waiting_consent_checkbox')));
      for (int i = 0; i < 11; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }

      expect(find.byKey(const ValueKey('waiting_consent_card')), findsNothing);
      expect(find.text('MAIN_SCREEN'), findsNothing);
      expect(find.byType(WaitingScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test(
        'CanonicalIdentity.isDoubleApproved fails closed on offline/pending/kinship and requires genuine server approval',
        () async {
      const email = 'verify.double@example.com';
      final approvedPrimary = <String, dynamic>{
        'id': email,
        'email': email,
        'email_uid': email,
        'approval_status': 'approved',
        'status': 'approved',
        'is_approved': true,
      };

      // 1. Offline / UnknownHostException -> fail closed (false)
      expect(
        await CanonicalIdentity.isDoubleApproved(
          db: _ThrowingFirestore(),
          emailUid: email,
          primaryData: approvedPrimary,
        ),
        isFalse,
      );

      // 2. Server doc missing -> fail closed (false)
      expect(
        await CanonicalIdentity.isDoubleApproved(
          db: _CacheOnlyFirestore(),
          emailUid: email,
          primaryData: approvedPrimary,
        ),
        isFalse,
      );

      // 3. Server doc still pending even if primaryData looked approved -> false
      expect(
        await CanonicalIdentity.isDoubleApproved(
          db: _StaticMapFirestore({
            email: {
              'email': email,
              'approval_status': 'pending',
              'status': 'pending',
              'is_approved': false,
            },
          }),
          emailUid: email,
          primaryData: approvedPrimary,
        ),
        isFalse,
      );

      // 4. Server doc is kinship-only -> false
      expect(
        await CanonicalIdentity.isDoubleApproved(
          db: _StaticMapFirestore({
            email: {
              'email': email,
              'is_kinship_only': true,
              'approval_status': 'approved',
              'is_approved': true,
            },
          }),
          emailUid: email,
          primaryData: approvedPrimary,
        ),
        isFalse,
      );

      // 5. Server doc belongs to another email -> false
      expect(
        await CanonicalIdentity.isDoubleApproved(
          db: _StaticMapFirestore({
            email: {
              'email': 'other.user@example.com',
              'approval_status': 'approved',
              'is_approved': true,
            },
          }),
          emailUid: email,
          primaryData: approvedPrimary,
        ),
        isFalse,
      );

      // 6. When requireWaitingConsent=false, double Admin approval matching owner -> true;
      //    with default (requireWaitingConsent=true), missing consent -> false!
      expect(
        await CanonicalIdentity.isDoubleApproved(
          db: _StaticMapFirestore({
            email: {
              'email': email,
              'approval_status': 'approved',
              'status': 'approved',
              'is_approved': true,
            },
          }),
          emailUid: email,
          primaryData: approvedPrimary,
          requireWaitingConsent: false,
        ),
        isTrue,
      );
      expect(
        await CanonicalIdentity.isDoubleApproved(
          db: _StaticMapFirestore({
            email: {
              'email': email,
              'approval_status': 'approved',
              'status': 'approved',
              'is_approved': true,
            },
          }),
          emailUid: email,
          primaryData: approvedPrimary,
        ),
        isFalse,
      );

      // 7. With requireWaitingConsent=true, missing waiting_consent_accepted fails closed!
      expect(
        await CanonicalIdentity.isDoubleApproved(
          db: _StaticMapFirestore({
            email: {
              'email': email,
              'approval_status': 'approved',
              'status': 'approved',
              'is_approved': true,
              'waiting_consent_accepted': false,
            },
          }),
          emailUid: email,
          primaryData: {
            ...approvedPrimary,
            'waiting_consent_accepted': true,
          },
          requireWaitingConsent: true,
        ),
        isFalse,
      );

      // 8. Both double Admin approval + waiting_consent_accepted=true -> true
      expect(
        await CanonicalIdentity.isDoubleApproved(
          db: _StaticMapFirestore({
            email: {
              'email': email,
              'approval_status': 'approved',
              'status': 'approved',
              'is_approved': true,
              'waiting_consent_accepted': true,
            },
          }),
          emailUid: email,
          primaryData: {
            ...approvedPrimary,
            'waiting_consent_accepted': true,
          },
          requireWaitingConsent: true,
        ),
        isTrue,
      );
    });

    test(
        'Zero-bypass guards require BOTH double admin approval and waiting_consent_accepted=true',
        () async {
      const email = 'zero.bypass@example.com';
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      // Local approval without consent tick is rejected when requireWaitingConsent=true
      await SessionIdentityGuard.recordApprovedOwner(
        prefs,
        uid: email,
        email: email,
        consentAccepted: false,
      );
      expect(
        SessionIdentityGuard.isLocalApprovalValidForUser(
          prefs,
          uid: email,
          email: email,
          requireWaitingConsent: true,
        ),
        isFalse,
      );

      // AuthFlowHelper requires server verification and the waiting consent flag.
      final user = _FakeAuthUser(uid: 'fb_zb_1', email: email);
      final withoutConsentDest = AuthFlowHelper.resolveDestination(
        firebaseUser: user,
        regResult: UserRegistrationResult(
          isRegistered: true,
          category: RegisteredCategory.matrimonial,
          status: 'approved',
          effectiveUid: email,
          data: {
            'id': email,
            'email': email,
            'is_approved': true,
            'approval_status': 'approved',
            'waiting_consent_accepted': false,
          },
        ),
        homePage: const Placeholder(key: Key('MAIN_HOME')),
      );
      expect(withoutConsentDest, isA<WaitingScreen>());

      final withConsentDest = AuthFlowHelper.resolveDestination(
        firebaseUser: user,
        regResult: UserRegistrationResult(
          isRegistered: true,
          category: RegisteredCategory.matrimonial,
          status: 'approved',
          effectiveUid: email,
          data: {
            'id': email,
            'email': email,
            'is_approved': true,
            'approval_status': 'approved',
            'waiting_consent_accepted': true,
          },
          serverVerifiedApproval: true,
        ),
        homePage: const Placeholder(key: Key('MAIN_HOME')),
      );
      expect(withConsentDest, isA<Placeholder>());

      // MainScreenAccessGuard rejects approved profile lacking waiting_consent_accepted=true
      MainScreenAccessGuard.clearSessionVerified();
      final missingConsentDecision = await MainScreenAccessGuard.verifyAccess(
        userOverride: user,
        dbOverride: _StaticMapFirestore({
          email: {
            'email': email,
            'is_approved': true,
            'approval_status': 'approved',
            'waiting_consent_accepted': false,
          },
        }),
        knownProfile: {
          'email': email,
          'is_approved': true,
          'approval_status': 'approved',
          'waiting_consent_accepted': false,
        },
      );
      expect(missingConsentDecision.isAllowed, isFalse);
      expect(
        missingConsentDecision.status,
        MainScreenAccessStatus.waitingRequired,
      );

      // MainScreenAccessGuard allows user ONLY once double approval AND consent hold
      final allowedDecision = await MainScreenAccessGuard.verifyAccess(
        userOverride: user,
        dbOverride: _StaticMapFirestore({
          email: {
            'email': email,
            'is_approved': true,
            'approval_status': 'approved',
            'waiting_consent_accepted': true,
          },
        }),
        knownProfile: {
          'email': email,
          'is_approved': true,
          'approval_status': 'approved',
          'waiting_consent_accepted': true,
        },
      );
      expect(allowedDecision.isAllowed, isTrue);
      expect(
        allowedDecision.status,
        MainScreenAccessStatus.allowedApprovedUser,
      );
      expect(
        SessionIdentityGuard.isLocalApprovalValidForUser(
          prefs,
          uid: email,
          email: email,
          requireWaitingConsent: true,
        ),
        isTrue,
      );

      // An Admin identity does not bypass server approval or waiting consent.
      final adminUser = _FakeAuthUser(
        uid: 'admin_uid',
        email: 'kurichar8@gmail.com',
      );
      final adminDecision = await MainScreenAccessGuard.verifyAccess(
        userOverride: adminUser,
      );
      expect(adminDecision.isAllowed, isFalse);
      expect(adminDecision.status, MainScreenAccessStatus.waitingRequired);
    });

    testWidgets(
        'DashboardApprovalWatcher immediately evicts unapproved/non-consented user and real-time revocations back to WaitingScreen',
        (tester) async {
      const email = 'evict.me@example.com';
      SharedPreferences.setMockInitialValues({});
      MainScreenAccessGuard.clearSessionVerified();

      final user = _FakeAuthUser(uid: 'fb_evict', email: email);
      final profiles = <String, Map<String, dynamic>>{
        email: {
          'email': email,
          'is_approved': true,
          'approval_status': 'approved',
          'waiting_consent_accepted': true,
        },
      };
      final streamCtrl =
          StreamController<DocumentSnapshot<Map<String, dynamic>>>.broadcast();
      addTearDown(streamCtrl.close);
      final watcher = DashboardApprovalWatcher();
      addTearDown(watcher.dispose);

      late BuildContext homeCtx;
      await tester.pumpWidget(
        MaterialApp(
          routes: {
            '/waiting': (_) => const Scaffold(body: Text('EVICTED_TO_WAITING')),
            '/guest': (_) => const Scaffold(body: Text('EVICTED_TO_GUEST')),
          },
          home: Builder(
            builder: (context) {
              homeCtx = context;
              return const Scaffold(body: Text('HOME_ACTIVE'));
            },
          ),
        ),
      );

      await watcher.startListening(
        homeCtx,
        email,
        dbOverride: _StaticMapFirestore(profiles, streamCtrl: streamCtrl),
        userOverride: user,
      );
      await tester.pump();
      expect(find.text('HOME_ACTIVE'), findsOneWidget);

      // Real-time admin unapproval (or missing consent) arrives while on Home -> instant eviction
      profiles[email] = {
        'email': email,
        'is_approved': false,
        'approval_status': 'pending',
        'waiting_consent_accepted': true,
      };
      streamCtrl.add(_StaticMapDocSnapshot(email, profiles[email]));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();

      expect(find.text('EVICTED_TO_WAITING'), findsOneWidget);
      expect(find.text('HOME_ACTIVE'), findsNothing);
    });

    testWidgets(
        'DashboardApprovalWatcher immediately evicts approved user missing waiting_consent_accepted on startup/resume',
        (tester) async {
      const email = 'no.consent@example.com';
      SharedPreferences.setMockInitialValues({
        'is_approved': true,
        'isApproved': true,
        'approval_status': 'approved',
        'approved_owner_uid': email,
        'approved_owner_email': email,
      });
      MainScreenAccessGuard.clearSessionVerified();

      final user = _FakeAuthUser(uid: 'fb_noconsent', email: email);
      final profiles = <String, Map<String, dynamic>>{
        email: {
          'email': email,
          'is_approved': true,
          'approval_status': 'approved',
          'waiting_consent_accepted': false,
        },
      };
      final watcher = DashboardApprovalWatcher();
      addTearDown(watcher.dispose);

      late BuildContext homeCtx;
      await tester.pumpWidget(
        MaterialApp(
          routes: {
            '/waiting': (_) => const Scaffold(body: Text('EVICTED_NO_CONSENT')),
          },
          home: Builder(
            builder: (context) {
              homeCtx = context;
              return const Scaffold(body: Text('HOME_ACTIVE'));
            },
          ),
        ),
      );

      await watcher.startListening(
        homeCtx,
        email,
        dbOverride: _StaticMapFirestore(profiles),
        userOverride: user,
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();

      expect(find.text('EVICTED_NO_CONSENT'), findsOneWidget);
      expect(find.text('HOME_ACTIVE'), findsNothing);
    });

    test(
        'CanonicalIdentity strict double-flag blocks single-flag, screenMode, and OTP Approved spoofs',
        () async {
      const email = 'strict.double@example.com';
      final user = _FakeAuthUser(uid: 'fb_strict_1', email: email);

      // 1. Only is_approved=true without approval_status='approved' -> FALSE
      expect(
        CanonicalIdentity.isApprovedMap({'is_approved': true}),
        isFalse,
      );
      expect(
        CanonicalIdentity.isApprovedMap({
          'is_approved': true,
          'approval_status': 'pending',
        }),
        isFalse,
      );

      // 2. Only approval_status='Approved' / screenMode='main' / status='live' (e.g. OTP verify) without is_approved=true -> FALSE
      expect(
        CanonicalIdentity.isApprovedMap({
          'approval_status': 'Approved',
          'status': 'live',
          'app_screen_override': 'main_screen',
          'current_screen': 'main_screen',
          'waiting_consent_accepted': true,
        }),
        isFalse,
      );

      // 3. is_approved=false EVEN with approval_status='approved' -> FALSE
      expect(
        CanonicalIdentity.isApprovedMap({
          'is_approved': false,
          'approval_status': 'approved',
          'waiting_consent_accepted': true,
        }),
        isFalse,
      );

      // 4. Both is_approved=true AND approval_status='approved' -> TRUE
      expect(
        CanonicalIdentity.isStrictlyDoubleApprovedMap({
          'is_approved': true,
          'approval_status': 'approved',
        }),
        isTrue,
      );

      // 5. MainScreenAccessGuard rejects partial approval even with waiting_consent_accepted=true
      MainScreenAccessGuard.clearSessionVerified();
      final partialDecision = await MainScreenAccessGuard.verifyAccess(
        userOverride: user,
        dbOverride: _StaticMapFirestore({
          email: {
            'email': email,
            'is_approved': false,
            'approval_status': 'approved',
            'waiting_consent_accepted': true,
          },
        }),
        knownProfile: {
          'email': email,
          'is_approved': false,
          'approval_status': 'approved',
          'waiting_consent_accepted': true,
        },
      );
      expect(partialDecision.isAllowed, isFalse);
      expect(partialDecision.status, MainScreenAccessStatus.waitingRequired);
    });

    testWidgets(
        'AuthWrapper 2s boot watchdog never jumps from WaitingScreen/loading to Main Screen without verified server approval',
        (tester) async {
      const email = 'watchdog.2s@example.com';
      SharedPreferences.setMockInitialValues({
        'hasAgreedTerms': true,
        'auth_user_id': email,
        'pending_user_id': email,
        'auth_user_email': email,
        'pending_user_email': email,
        'approved_owner_uid': email,
        'approved_owner_email': email,
        'is_approved': true,
        'isApproved': true,
        'is_registered': true,
        'waiting_platform_consent_dismissed_$email': true,
      });
      MainScreenAccessGuard.clearSessionVerified();

      await tester.pumpWidget(
        const MaterialApp(
          home: AuthWrapper(
            child: Scaffold(body: Text('MAIN_SCREEN_BYPASSED')),
          ),
        ),
      );

      for (final stepMs in [100, 900, 1100, 1000]) {
        await tester.pump(Duration(milliseconds: stepMs));
        expect(find.text('MAIN_SCREEN_BYPASSED'), findsNothing);
      }

      expect(find.byType(WaitingScreen), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    test(
        'Stale admin flags, single-flag local cache, and cached super-admin email spoofing are strictly blocked',
        () async {
      // 1. CanonicalIdentity.isAdminMap rejects pending/unapproved/rejected/deleted/banned docs with stale role=admin
      expect(
        CanonicalIdentity.isAdminMap({
          'role': 'admin',
          'isAdmin': true,
          'is_approved': false,
          'approval_status': 'pending',
        }),
        isFalse,
      );
      expect(
        CanonicalIdentity.isAdminMap({
          'role': 'super_admin',
          'approval_status': 'rejected',
        }),
        isFalse,
      );
      expect(
        CanonicalIdentity.isAdminMap({
          'role': 'admin',
          'isAdmin': true,
        }),
        isTrue,
      );

      // 2. SessionIdentityGuard rejects single-flag local approval and unowned approval cache
      SharedPreferences.setMockInitialValues({
        'is_approved': true,
        'approved_owner_uid': 'single@example.com',
        'approved_owner_email': 'single@example.com',
      });
      var prefs = await SharedPreferences.getInstance();
      expect(
        SessionIdentityGuard.isLocalApprovalValidForUser(
          prefs,
          uid: 'single@example.com',
          email: 'single@example.com',
        ),
        isFalse,
      );

      SharedPreferences.setMockInitialValues({
        'approval_status': 'approved',
        'is_approved': true,
        'waiting_consent_accepted': true,
      });
      prefs = await SharedPreferences.getInstance();
      expect(
        SessionIdentityGuard.isLocalApprovalValidForUser(
          prefs,
          uid: 'unowned@example.com',
          email: 'unowned@example.com',
          requireWaitingConsent: true,
        ),
        isFalse,
      );

      // 3. Cached super-admin email in SharedPreferences cannot bypass FirebaseAuth identity
      SharedPreferences.setMockInitialValues({
        'auth_user_email': 'kurichar8@gmail.com',
        'pending_user_email': 'kurichar8@gmail.com',
        'approved_owner_email': 'pending.user@example.com',
        'approved_owner_uid': 'pending.user@example.com',
      });
      MainScreenAccessGuard.clearSessionVerified();
      final spoofedUser = _FakeAuthUser(
        uid: 'fb_spoof_check',
        email: 'pending.user@example.com',
      );
      final decision = await MainScreenAccessGuard.verifyAccess(
        userOverride: spoofedUser,
        dbOverride: _StaticMapFirestore({
          'pending.user@example.com': {
            'email': 'pending.user@example.com',
            'is_approved': false,
            'approval_status': 'pending',
            'waiting_consent_accepted': true,
          },
        }),
        knownProfile: {
          'email': 'pending.user@example.com',
          'is_approved': false,
          'approval_status': 'pending',
          'waiting_consent_accepted': true,
        },
      );
      expect(decision.isAllowed, isFalse);
      expect(decision.status, MainScreenAccessStatus.waitingRequired);
    });

    testWidgets(
      'WaitingScreen stays blocked when unapproved, then immediately transitions to /home when Admin sets is_approved & approval_status=approved with stale flags and pending users doc',
      (tester) async {
        const email = 'approve.live@example.com';
        const authUid = 'auth_live_1';
        SharedPreferences.setMockInitialValues({
          'auth_user_email': email,
          'pending_user_email': email,
          'auth_user_id': email,
          'pending_user_id': email,
          'is_registered': true,
        });
        MainScreenAccessGuard.clearSessionVerified();

        final profiles = <String, Map<String, dynamic>>{
          email: {
            'id': email,
            'email': email,
            'auth_uid': authUid,
            'is_approved': false,
            'isApproved': false,
            'admin_approved': false,
            'approved': false,
            'status': 'PENDING',
            'approval_status': 'pending',
            'waiting_consent_accepted': true,
          },
          authUid: {
            'id': authUid,
            'email': email,
            'is_approved': false,
            'approval_status': 'pending',
            'waiting_consent_accepted': false,
          },
        };
        final usersDocs = <String, Map<String, dynamic>>{
          authUid: {
            'email': email,
            'is_approved': false,
            'approval_status': 'pending',
          },
        };
        final profileCtrl = StreamController<
            DocumentSnapshot<Map<String, dynamic>>>.broadcast();
        final usersCtrl = StreamController<
            DocumentSnapshot<Map<String, dynamic>>>.broadcast();
        addTearDown(profileCtrl.close);
        addTearDown(usersCtrl.close);

        final db = _StaticMapFirestore(
          profiles,
          usersById: usersDocs,
          streamCtrl: profileCtrl,
          usersStreamCtrl: usersCtrl,
        );
        final user = _FakeAuthUser(uid: authUid, email: email);

        await tester.pumpWidget(
          MaterialApp(
            routes: {
              '/home': (_) => const Scaffold(body: Text('MAIN_SCREEN_HOME')),
              '/guest': (_) => const Scaffold(body: Text('GUEST_SCREEN')),
            },
            home: WaitingScreen(
              firestoreOverride: db,
              userOverride: user,
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump();

        // Emit initial pending snapshot -> strictly blocked
        profileCtrl.add(_StaticMapDocSnapshot(email, profiles[email]));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump();
        expect(find.text('MAIN_SCREEN_HOME'), findsNothing);

        // Admin approves canonical kurichiyar_profiles/<email>, leaving stale
        // registration flags & unapproved users/<authUid> doc untouched.
        profiles[email] = {
          'id': email,
          'email': email,
          'auth_uid': authUid,
          'is_approved': true,
          'isApproved': false,
          'admin_approved': false,
          'approved': false,
          'status': 'PENDING',
          'approval_status': 'approved',
          'waiting_consent_accepted': true,
        };
        profileCtrl.add(_StaticMapDocSnapshot(email, profiles[email]));
        // Poison attempt from stale users/<authUid> right after approval
        usersCtrl.add(_StaticMapDocSnapshot(authUid, usersDocs[authUid]));

        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pumpAndSettle();

        expect(find.text('MAIN_SCREEN_HOME'), findsOneWidget);
        expect(
          MainScreenAccessGuard.hasRecentSessionVerification(email,
              altUid: authUid),
          isTrue,
        );
        final prefs = await SharedPreferences.getInstance();
        expect(
          SessionIdentityGuard.hasLocalWaitingConsentForUser(
            prefs,
            uid: email,
            email: email,
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'WaitingScreen blocks approved profile without consent, then opens /home once waiting_consent_accepted becomes true',
      (tester) async {
        const email = 'consent.later@example.com';
        const authUid = 'auth_consent_2';
        SharedPreferences.setMockInitialValues({
          'auth_user_email': email,
          'pending_user_email': email,
          'auth_user_id': email,
          'pending_user_id': email,
          'is_registered': true,
        });
        MainScreenAccessGuard.clearSessionVerified();

        final profiles = <String, Map<String, dynamic>>{
          email: {
            'id': email,
            'email': email,
            'auth_uid': authUid,
            'is_approved': true,
            'approval_status': 'approved',
            'waiting_consent_accepted': false,
          },
        };
        final profileCtrl = StreamController<
            DocumentSnapshot<Map<String, dynamic>>>.broadcast();
        addTearDown(profileCtrl.close);
        final db = _StaticMapFirestore(profiles, streamCtrl: profileCtrl);
        final user = _FakeAuthUser(uid: authUid, email: email);

        await tester.pumpWidget(
          MaterialApp(
            routes: {
              '/home': (_) => const Scaffold(body: Text('MAIN_SCREEN_HOME')),
              '/guest': (_) => const Scaffold(body: Text('GUEST_SCREEN')),
            },
            home: WaitingScreen(
              firestoreOverride: db,
              userOverride: user,
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump();

        // Approved but missing consent -> stays blocked even if doc updated
        profileCtrl.add(_StaticMapDocSnapshot(email, profiles[email]));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump();
        expect(find.text('MAIN_SCREEN_HOME'), findsNothing);

        // User accepts consent -> waiting_consent_accepted flips to true in Firestore
        profiles[email] = {
          ...profiles[email]!,
          'waiting_consent_accepted': true,
        };
        profileCtrl.add(_StaticMapDocSnapshot(email, profiles[email]));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pumpAndSettle();

        expect(find.text('MAIN_SCREEN_HOME'), findsOneWidget);
      },
    );

    testWidgets(
      'VerificationPendingScreen transitions immediately to /home upon Admin approval while consent is accepted and preserves consent prefs',
      (tester) async {
        const email = 'vps.live@example.com';
        const authUid = 'auth_vps_3';
        SharedPreferences.setMockInitialValues({
          'auth_user_email': email,
          'pending_user_email': email,
          'auth_user_id': email,
          'pending_user_id': email,
          'is_registered': true,
        });
        MainScreenAccessGuard.clearSessionVerified();

        final profiles = <String, Map<String, dynamic>>{
          email: {
            'id': email,
            'email': email,
            'auth_uid': authUid,
            'is_approved': false,
            'isApproved': false,
            'admin_approved': false,
            'approved': false,
            'status': 'PENDING',
            'approval_status': 'pending',
            'waiting_consent_accepted': true,
          },
        };
        final profileCtrl = StreamController<
            DocumentSnapshot<Map<String, dynamic>>>.broadcast();
        addTearDown(profileCtrl.close);
        final db = _StaticMapFirestore(profiles, streamCtrl: profileCtrl);
        final user = _FakeAuthUser(uid: authUid, email: email);

        await tester.pumpWidget(
          MaterialApp(
            routes: {
              '/home': (_) => const Scaffold(body: Text('VPS_MAIN_HOME')),
              '/guest': (_) => const Scaffold(body: Text('VPS_GUEST')),
            },
            home: VerificationPendingScreen(
              firestoreOverride: db,
              userOverride: user,
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump();

        // Pending emission stays on VerificationPendingScreen
        profileCtrl.add(_StaticMapDocSnapshot(email, profiles[email]));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump();
        expect(find.text('VPS_MAIN_HOME'), findsNothing);

        // Admin approves with only is_approved + approval_status
        profiles[email] = {
          ...profiles[email]!,
          'is_approved': true,
          'approval_status': 'approved',
        };
        profileCtrl.add(_StaticMapDocSnapshot(email, profiles[email]));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pumpAndSettle();

        expect(find.text('VPS_MAIN_HOME'), findsOneWidget);
        final prefs = await SharedPreferences.getInstance();
        expect(
          SessionIdentityGuard.hasLocalWaitingConsentForUser(
            prefs,
            uid: email,
            email: email,
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'DashboardApprovalWatcher does NOT evict approved user back to /waiting when stale users/<authUid> or duplicate <authUid> doc emits pending',
      (tester) async {
        const email = 'stay.home@example.com';
        const authUid = 'fb_stay_home';
        SharedPreferences.setMockInitialValues({});
        MainScreenAccessGuard.clearSessionVerified();

        final user = _FakeAuthUser(uid: authUid, email: email);
        final profiles = <String, Map<String, dynamic>>{
          email: {
            'id': email,
            'email': email,
            'is_approved': true,
            'approval_status': 'approved',
            'waiting_consent_accepted': true,
          },
          authUid: {
            'id': authUid,
            'email': email,
            'is_approved': false,
            'approval_status': 'pending',
            'waiting_consent_accepted': false,
          },
        };
        final usersDocs = <String, Map<String, dynamic>>{
          authUid: {
            'email': email,
            'is_approved': false,
            'approval_status': 'pending',
          },
        };
        final profileCtrl = StreamController<
            DocumentSnapshot<Map<String, dynamic>>>.broadcast();
        final usersCtrl = StreamController<
            DocumentSnapshot<Map<String, dynamic>>>.broadcast();
        addTearDown(profileCtrl.close);
        addTearDown(usersCtrl.close);

        final watcher = DashboardApprovalWatcher();
        addTearDown(watcher.dispose);

        late BuildContext homeCtx;
        await tester.pumpWidget(
          MaterialApp(
            routes: {
              '/waiting': (_) =>
                  const Scaffold(body: Text('EVICTED_TO_WAITING')),
              '/guest': (_) => const Scaffold(body: Text('EVICTED_TO_GUEST')),
            },
            home: Builder(
              builder: (context) {
                homeCtx = context;
                return const Scaffold(body: Text('HOME_ACTIVE'));
              },
            ),
          ),
        );

        await watcher.startListening(
          homeCtx,
          email,
          dbOverride: _StaticMapFirestore(
            profiles,
            usersById: usersDocs,
            streamCtrl: profileCtrl,
            usersStreamCtrl: usersCtrl,
          ),
          userOverride: user,
        );
        await tester.pump();
        expect(find.text('HOME_ACTIVE'), findsOneWidget);

        // Stale duplicate kurichiyar_profiles/<authUid> & users/<authUid> emit pending
        profileCtrl.add(_StaticMapDocSnapshot(authUid, profiles[authUid]));
        usersCtrl.add(_StaticMapDocSnapshot(authUid, usersDocs[authUid]));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();

        expect(find.text('HOME_ACTIVE'), findsOneWidget);
        expect(find.text('EVICTED_TO_WAITING'), findsNothing);
      },
    );

    test(
      'EmailRegistrationStatusEval and CanonicalIdentity handle partial Admin update + Email-OTP fallback cleanly without blocking',
      () async {
        const email = 'partial.admin@example.com';
        const authUid = 'otp_uid_88';
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        // Candidate list with stale users/authUid BEFORE canonical kurichiyar_profiles/<email>
        final res = await EmailRegistrationStatusEval.evaluate(
          candidates: [
            {
              '_id': authUid,
              '_col': 'users',
              'email': email,
              'is_approved': false,
              'isApproved': false,
              'admin_approved': false,
              'approved': false,
              'status': 'PENDING',
              'approval_status': 'pending',
            },
            {
              '_id': authUid,
              '_col': 'kurichiyar_profiles',
              'email': email,
              'is_approved': false,
              'status': 'PENDING',
              'approval_status': 'pending',
            },
            {
              '_id': email,
              '_col': 'kurichiyar_profiles',
              'email': email,
              'is_approved': true,
              'isApproved': false,
              'admin_approved': false,
              'approved': false,
              'status': 'PENDING',
              'approval_status': 'approved',
              'waiting_consent_accepted': true,
            },
          ],
          prefs: prefs,
          fallbackUid: authUid,
          fallbackEmail: email,
        );

        expect(res.status, 'approved');
        expect(res.isApproved, isTrue);
        expect(res.effectiveUid, email);
        expect(
          SessionIdentityGuard.hasLocalWaitingConsentForUser(
            prefs,
            uid: email,
            email: email,
          ),
          isTrue,
        );

        // VerifyDoubleApproval called with authUid resolves canonical kurichiyar_profiles/<email>
        final db = _StaticMapFirestore({
          authUid: {
            'email': email,
            'is_approved': false,
            'approval_status': 'pending',
          },
          email: {
            'email': email,
            'is_approved': true,
            'isApproved': false,
            'admin_approved': false,
            'approved': false,
            'status': 'PENDING',
            'approval_status': 'approved',
            'waiting_consent_accepted': true,
          },
        });
        final verified = await CanonicalIdentity.verifyDoubleApproval(
          db: db,
          emailUid: authUid,
          primaryData: {
            'email': email,
            'is_approved': true,
            'approval_status': 'approved',
            'waiting_consent_accepted': true,
          },
          requireWaitingConsent: true,
        );
        expect(verified.approved, isTrue);
      },
    );
  });
}
