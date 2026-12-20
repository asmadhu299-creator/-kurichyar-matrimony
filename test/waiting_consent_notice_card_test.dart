import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/features/registration/services/waiting_consent_persistence_service.dart';
import 'package:kurichiyar_matrimony/features/registration/waiting_screen.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/verification_pending_screen.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/waiting_consent_notice_card.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/waiting_consent_notice_content.dart';

// ignore: subtype_of_sealed_class
class _FakeDocumentReference extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  final String pathKey;
  final Map<String, Map<String, dynamic>> store;

  _FakeDocumentReference(this.pathKey, this.store);

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    final existing = store[pathKey] ?? <String, dynamic>{};
    store[pathKey] = {...existing, ...data};
  }
}

// ignore: subtype_of_sealed_class
class _FakeCollectionReference extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  final String colName;
  final Map<String, Map<String, dynamic>> store;

  _FakeCollectionReference(this.colName, this.store);

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    return _FakeDocumentReference('$colName/${path ?? "auto"}', store);
  }
}

class _FakeFirestore extends Fake implements FirebaseFirestore {
  final Map<String, Map<String, dynamic>> store = {};

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) {
    return _FakeCollectionReference(collectionPath, store);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('WaitingConsentNoticeCard shows all required Malayalam copy cleanly on 320px width', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: WaitingConsentNoticeCard(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('പ്രൊഫൈൽ പരിശോധന പുരോഗമിക്കുന്നു'), findsOneWidget);
    expect(
      find.text('ഇതൊരു പ്ലാറ്റ്‌ഫോം മാത്രമാണ് — അനുയോജ്യമായ പങ്കാളിയെ കണ്ടെത്താൻ നിങ്ങളെ സഹായിക്കുന്ന ഒരു വേദി.'),
      findsOneWidget,
    );
    expect(
      find.text('വീട്ടുകാരോട് പറഞ്ഞ്, പരസ്പരം സംസാരിച്ച്, കാര്യങ്ങൾ നേരിട്ട് ഉറപ്പിക്കേണ്ടത് നിങ്ങളാണ്.'),
      findsOneWidget,
    );
    for (final pt in WaitingConsentNoticeContent.points) {
      expect(find.text(pt), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('waiting_consent_checkbox')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Checking consent checkbox dismisses card and persists in SharedPreferences', (tester) async {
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

    expect(find.byKey(const ValueKey('waiting_consent_card')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('waiting_consent_checkbox')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('waiting_consent_card')), findsNothing);
    expect(find.text('പ്രൊഫൈൽ പരിശോധന പുരോഗമിക്കുന്നു'), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('waiting_platform_consent_dismissed'), isTrue);
  });

  testWidgets('Card remains hidden on reopen when already dismissed in prefs', (tester) async {
    SharedPreferences.setMockInitialValues({'waiting_platform_consent_dismissed': true});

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

    expect(find.byKey(const ValueKey('waiting_consent_card')), findsNothing);
    expect(find.text('പ്രൊഫൈൽ പരിശോധന പുരോഗമിക്കുന്നു'), findsNothing);
  });

  testWidgets('VerificationPendingScreen shows consent card cleanly on 320px width and hides on tick', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    expect(const WaitingScreen(), isA<WaitingScreen>());

    await tester.pumpWidget(
      const MaterialApp(
        home: VerificationPendingScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(VerificationPendingScreen), findsOneWidget);
    expect(find.text('പ്രൊഫൈൽ പരിശോധന പുരോഗമിക്കുന്നു'), findsOneWidget);
    expect(
      find.text('വീട്ടുകാരോട് പറഞ്ഞ്, പരസ്പരം സംസാരിച്ച്, കാര്യങ്ങൾ നേരിട്ട് ഉറപ്പിക്കേണ്ടത് നിങ്ങളാണ്.'),
      findsOneWidget,
    );

    final checkbox = find.byKey(const ValueKey('waiting_consent_checkbox'));
    await tester.ensureVisible(checkbox);
    await tester.pump();
    await tester.tap(checkbox);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(find.byKey(const ValueKey('waiting_consent_card')), findsNothing);
    expect(find.text('നിങ്ങളുടെ പ്രൊഫൈൽ അഡ്മിന്റെ പരിശോധനയിലാണ്'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  test('saveAcknowledged persists email-derived UID, accepted flag, and timestamp in Firestore without modifying approval flags', () async {
    const emailUid = 'applicant.meera@example.com';
    const authUid = 'firebase_auth_uid_77';
    SharedPreferences.setMockInitialValues({
      'pending_user_email': emailUid,
      'pending_user_id': authUid,
    });

    final fakeDb = _FakeFirestore();
    final fixedTime = DateTime.utc(2026, 12, 15, 1, 30, 0);

    final savedIso = await WaitingConsentPersistenceService.saveAcknowledged(
      dbOverride: fakeDb,
      now: fixedTime,
      authUidOverride: authUid,
    );

    expect(savedIso, '2026-12-15T01:30:00.000Z');
    for (final col in const ['kurichiyar_profiles', 'users', 'profiles']) {
      for (final id in const [authUid, emailUid]) {
        final doc = fakeDb.store['$col/$id'];
        expect(doc, isNotNull, reason: 'Expected $col/$id to be updated');
        expect(doc!['waiting_consent_accepted'], isTrue);
        expect(doc['waiting_consent_uid'], emailUid);
        expect(doc['waiting_consent_email_uid'], emailUid);
        expect(doc['waiting_consent_auth_uid'], authUid);
        expect(doc['waiting_consent_accepted_at'], savedIso);
        expect(doc['waiting_consent_timestamp'], isA<FieldValue>());
        expect(doc.containsKey('is_approved'), isFalse);
        expect(doc.containsKey('approval_status'), isFalse);
      }
    }

    final logEntry = fakeDb.store.entries
        .where((e) => e.key.startsWith('user_consent_logs/${emailUid}_waiting_'))
        .map((e) => e.value)
        .firstOrNull;
    expect(logEntry, isNotNull);
    expect(logEntry!['user_id'], emailUid);
    expect(logEntry['email_uid'], emailUid);
    expect(logEntry['auth_uid'], authUid);
    expect(logEntry['accepted'], isTrue);
    expect(logEntry['accepted_at_iso'], savedIso);
  });

  testWidgets('WaitingConsentNoticeCard stays hidden when remoteAccepted is true even with empty SharedPreferences', (tester) async {
    const emailUid = 'remote.synced@example.com';
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WaitingConsentNoticeCard(
              explicitEmailUid: emailUid,
              remoteAccepted: true,
              remoteAcceptedAt: '2026-12-15T01:30:00.000Z',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('waiting_consent_card')), findsNothing);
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
  });

  testWidgets('WaitingScreen renders consent card with zero overflow at 320x480 and 1.3x text scale and hides on tick', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    SharedPreferences.setMockInitialValues({
      'pending_user_email': 'waiting.user@example.com',
      'pending_user_id': 'waiting.user@example.com',
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(320, 480),
            textScaler: TextScaler.linear(1.3),
          ),
          child: WaitingScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(WaitingScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('waiting_consent_card')), findsOneWidget);

    final checkbox = find.byKey(const ValueKey('waiting_consent_checkbox'));
    await tester.ensureVisible(checkbox);
    await tester.pump();
    await tester.tap(checkbox);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(find.byKey(const ValueKey('waiting_consent_card')), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });
}
