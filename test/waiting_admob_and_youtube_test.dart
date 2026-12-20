import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/services/admob_service.dart';
import 'package:kurichiyar_matrimony/core/services/support_contact_service.dart';
import 'package:kurichiyar_matrimony/core/utils/youtube_url_helper.dart';
import 'package:kurichiyar_matrimony/core/widgets/ad_banner_widget.dart';
import 'package:kurichiyar_matrimony/features/registration/waiting_screen.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/verification_pending_screen.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/waiting_youtube_video_card.dart';

class _TestHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockHttpClient();
}

class _MockHttpClient implements HttpClient {
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _MockHttpClientRequest();
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _MockHttpClientRequest();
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
  int get contentLength => _kTransparentPng.length;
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
    return Stream<List<int>>.value(_kTransparentPng).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

final Uint8List _kTransparentPng = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x74, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    HttpOverrides.global = _TestHttpOverrides();
    SharedPreferences.setMockInitialValues({
      'pending_user_email': 'waiting.media@example.com',
      'pending_user_id': 'waiting.media@example.com',
      'auth_user_email': 'waiting.media@example.com',
      'auth_user_id': 'waiting.media@example.com',
      'is_registered': true,
      'registration_submitted': true,
      'approval_status': 'pending',
    });
    SupportContactService.instance.resetForTesting();
  });

  tearDown(() {
    SupportContactService.instance.resetForTesting();
  });

  test('YouTubeUrlHelper parses watch, shorts, youtu.be, and embed URLs cleanly and rejects invalid inputs', () {
    expect(
      YouTubeUrlHelper.extractVideoId('https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=12s'),
      'dQw4w9WgXcQ',
    );
    expect(
      YouTubeUrlHelper.extractVideoId('https://youtu.be/dQw4w9WgXcQ?si=abc123'),
      'dQw4w9WgXcQ',
    );
    expect(
      YouTubeUrlHelper.extractVideoId('https://youtube.com/shorts/dQw4w9WgXcQ'),
      'dQw4w9WgXcQ',
    );
    expect(
      YouTubeUrlHelper.extractVideoId('m.youtube.com/live/dQw4w9WgXcQ'),
      'dQw4w9WgXcQ',
    );
    expect(
      YouTubeUrlHelper.normalizeWatchUrl('https://youtu.be/dQw4w9WgXcQ'),
      'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
    );
    expect(
      YouTubeUrlHelper.thumbnailUrl('https://youtu.be/dQw4w9WgXcQ'),
      'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
    );
    expect(YouTubeUrlHelper.extractVideoId(''), isNull);
    expect(YouTubeUrlHelper.extractVideoId('https://example.com/watch?v=dQw4w9WgXcQ'), isNull);
    expect(YouTubeUrlHelper.extractVideoId('https://youtube.com/watch?v=short'), isNull);
  });

  test('SupportContactInfo and SupportContactService persist, normalize, and clear waiting_youtube_url', () async {
    final parsed = SupportContactInfo.fromMap({
      'phone': '+91 81290 57934',
      'waiting_youtube_url': 'https://youtube.com/shorts/dQw4w9WgXcQ',
    });
    expect(parsed.waitingYoutubeUrl, 'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
    expect(parsed.hasWaitingYoutubeVideo, isTrue);

    final cleared = SupportContactInfo.fromMap(
      const {'waiting_youtube_url': ''},
      fallback: parsed,
    );
    expect(cleared.waitingYoutubeUrl, '');
    expect(cleared.hasWaitingYoutubeVideo, isFalse);

    final saved = await SupportContactService.instance.saveSettings(
      phone: '+91 81290 57934',
      email: 'Kurichar8@gmail.com',
      website: 'kurichiyarmatrimony.app',
      waitingYoutubeUrl: 'https://youtu.be/dQw4w9WgXcQ',
    );
    expect(saved.waitingYoutubeUrl, 'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
    expect(SupportContactService.instance.waitingYoutubeUrl, 'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
  });

  test('AdMobService exposes official Google test banner ad unit IDs', () {
    expect(
      AdMobService.resolveBannerAdUnitId(null),
      AdMobService.androidTestBannerAdUnitId,
    );
    expect(
      AdMobService.resolveBannerAdUnitId(''),
      AdMobService.androidTestBannerAdUnitId,
    );
  });

  testWidgets('WaitingYoutubeVideoCard hides when empty and launches external URL with zero overflow at 320px', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    Uri? launchedUri;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 480),
            textScaler: TextScaler.linear(1.3),
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: WaitingYoutubeVideoCard(
                onLaunchOverride: (uri) async {
                  launchedUri = uri;
                  return true;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('waiting_youtube_video_card')), findsNothing);

    SupportContactService.instance.setTestOverride(
      const SupportContactInfo(
        waitingYoutubeUrl: 'https://youtube.com/shorts/dQw4w9WgXcQ',
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('waiting_youtube_video_card')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('waiting_youtube_watch_button')));
    await tester.pump();
    expect(launchedUri?.toString(), 'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
    expect(tester.takeException(), isNull);
  });

  testWidgets('WaitingScreen & VerificationPendingScreen replace static AdMob Banner Slot and toggle Admin YouTube card safely', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: WaitingScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('AdMob Banner Slot'), findsNothing);
    expect(find.byType(AdBannerWidget), findsOneWidget);
    expect(find.byKey(const ValueKey('waiting_youtube_video_card')), findsNothing);

    SupportContactService.instance.setTestOverride(
      const SupportContactInfo(
        waitingYoutubeUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('waiting_youtube_video_card')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      const MaterialApp(
        home: VerificationPendingScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AdBannerWidget), findsOneWidget);
    expect(find.byKey(const ValueKey('waiting_youtube_video_card')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });
}
