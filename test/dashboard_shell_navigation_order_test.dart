import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/models/user_profile.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import 'package:kurichiyar_matrimony/features/dashboard/dashboard_shell.dart';
import 'package:kurichiyar_matrimony/features/dashboard/home_tab.dart';
import 'package:kurichiyar_matrimony/features/matching/matches_page.dart';
import 'package:kurichiyar_matrimony/features/chat/chat_tab.dart';
import 'package:kurichiyar_matrimony/features/settings/settings_page.dart';
import 'package:kurichiyar_matrimony/app/kurichiyar_matrimony_app.dart';

class _TestHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _MockHttpClient();
  }
}

class _MockHttpClient implements HttpClient {
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _MockHttpClientRequest();
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _MockHttpClientRequest();
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientRequest implements HttpClientRequest {
  @override
  HttpHeaders get headers => _MockHttpHeaders();
  @override
  Future<HttpClientResponse> close() async => _MockHttpClientResponse();
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientResponse implements HttpClientResponse {
  @override
  int get statusCode => 200;
  @override
  int get contentLength => _kTransparentImage.length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_kTransparentImage).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

final Uint8List _kTransparentImage = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // This test exercises tab layout after the approval gate.
    KurichiyarMatrimonyApp.isTesting = true;
    HttpOverrides.global = _TestHttpOverrides();
    SharedPreferences.setMockInitialValues({
      'app_lock_enabled': false,
    });

    final testUser = UserProfile.fromMap({
      'id': 'test_user_matrimony_1',
      'email': 'test@kurichiyar.com',
      'name': 'വിപിൻ കുറിച്ച്യർ',
      'gender': 'Male',
      'marital_status': 'Never Married',
      'age': 26,
      'father_tharavadu': 'കാര്യമ്പത്ത്',
      'mother_tharavadu': 'നെല്ലിക്കണ്ടി',
      'photo_url': 'assets/images/default_avatar.png',
      'is_approved': true,
      'status': 'approved',
      'role': 'user',
      'is_premium': true,
      'plan_tier': 'VIP',
      'plan_status': 'active',
    });
    MockData().setCurrentUser(testUser);

    // Suppress unmocked backend Firebase errors in test runner
    FlutterError.onError = (FlutterErrorDetails details) {
      final msg = details.exceptionAsString();
      if (msg.contains('[core/no-app]') ||
          msg.contains('FirebaseException') ||
          msg.contains('fcm')) {
        return;
      }
      FlutterError.presentError(details);
    };
  });
  tearDown(() => KurichiyarMatrimonyApp.isTesting = false);

  group('DashboardShell Tab Navigation Order Alignment Tests', () {
    testWidgets('Dashboard bottom navigation strictly follows 5 core data structure tabs in exact order',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: DashboardShell(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // 1. Locate BottomNavigationBar
      final navBarFinder = find.byType(BottomNavigationBar);
      expect(navBarFinder, findsOneWidget);

      final BottomNavigationBar navBar = tester.widget(navBarFinder);
      expect(navBar.items.length, equals(5));

      // 2. Verify Tab 0: Home / Feed
      expect(navBar.items[0].label, anyOf(equals('Home'), equals('ഹോം')));
      expect(navBar.currentIndex, equals(0));
      expect(find.byType(HomeTab), findsOneWidget);

      // 3. Verify Tab 1: Family Tree / Kinship
      expect(navBar.items[1].label, equals('Family Tree'));

      // 4. Verify Tab 2: Matches
      expect(navBar.items[2].label, anyOf(equals('Matches'), equals('പൊരുത്തങ്ങൾ')));

      // 5. Verify Tab 3: Messages / Chat
      expect(navBar.items[3].label, anyOf(equals('Chat'), equals('സന്ദേശങ്ങൾ')));

      // 6. Verify Tab 4: Settings
      expect(navBar.items[4].label, anyOf(equals('Settings'), equals('ക്രമീകരണങ്ങൾ')));

      // 7. Tap Tab 2 (Matches) and verify MatchesScreen is active
      await tester.tap(find.text(navBar.items[2].label!));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(MatchesScreen), findsOneWidget);

      // 8. Tap Tab 3 (Chat) and verify ChatTab is active
      await tester.tap(find.text(navBar.items[3].label!));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(ChatTab), findsOneWidget);

      // 9. Tap Tab 4 (Settings) and verify SettingsPage is active
      await tester.tap(find.text(navBar.items[4].label!));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(SettingsPage), findsOneWidget);

      // 10. Tap Tab 0 (Home) and verify HomeTab is active again
      await tester.tap(find.text(navBar.items[0].label!));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(HomeTab), findsOneWidget);
    });
  });
}
