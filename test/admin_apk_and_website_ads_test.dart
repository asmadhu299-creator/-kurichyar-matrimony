import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/services/in_app_update/in_app_update_models.dart';
import 'package:kurichiyar_matrimony/features/admin/admin_web_portal_screen.dart';
import 'package:kurichiyar_matrimony/features/admin/services/admin_website_ads_service.dart';
import 'package:kurichiyar_matrimony/features/admin/services/cloud_storage_apk_service.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/post_registration_platform_prompt_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AppVersionInfo APK metadata extraction', () {
    test('extracts file name from Firebase encoded storage URL', () {
      const fbUrl =
          'https://firebasestorage.googleapis.com/v0/b/kurichya-matrimony.firebasestorage.app/o/app_releases%2F173400_kurichiyar_v1.0.4.apk?alt=media&token=abc';
      final info = AppVersionInfo.fromMap({
        'version_name': '1.0.4',
        'version_code': 6,
        'apk_url': fbUrl,
        'file_size': '44.2 MB',
        'published_at_iso': '2026-12-14T10:00:00Z',
      });

      expect(info.isEligibleForDelivery, isTrue);
      expect(info.fileName, '173400_kurichiyar_v1.0.4.apk');
      expect(info.fileSize, '44.2 MB');
      expect(info.uploadedAt, '2026-12-14T10:00:00Z');
      expect(
        CloudStorageApkService.detectProvider(fbUrl),
        ApkStorageProvider.firebaseStorage,
      );
    });

    test('prefers explicit apk_file_name over URL and marks deleted inactive', () {
      const sbUrl =
          'https://noidreeslytswkmsnmcn.supabase.co/storage/v1/object/public/app_releases/173400_app.apk';
      final deletedInfo = AppVersionInfo.fromMap({
        'version_name': '1.0.3',
        'version_code': 5,
        'apk_file_name': 'kurichiyar-v1.0.3.apk',
        'apk_url': sbUrl,
        'is_deleted': true,
      });

      expect(deletedInfo.fileName, 'kurichiyar-v1.0.3.apk');
      expect(deletedInfo.isEligibleForDelivery, isFalse);
      expect(
        CloudStorageApkService.detectProvider(sbUrl),
        ApkStorageProvider.supabaseStorage,
      );
    });

    test('DeletedReleaseBlocklist blocks tombstoned version code and key', () {
      final blocklist = DeletedReleaseBlocklist.fromMap({
        'deleted_version_codes': [5],
        'deleted_release_keys': ['1.0.3__5'],
        'deleted_version_names': ['1.0.2'],
      });

      expect(
        blocklist.isBlocked(versionName: '1.0.3', versionCode: 5),
        isTrue,
      );
      expect(
        blocklist.isBlocked(versionName: '1.0.4', versionCode: 6),
        isFalse,
      );
      expect(
        blocklist.isBlocked(versionName: '1.0.2', versionCode: 0),
        isTrue,
      );
    });
  });

  group('CloudStorageApkService formatting', () {
    test('formats byte sizes cleanly', () {
      expect(CloudStorageApkService.formatByteSize(512), '512 B');
      expect(CloudStorageApkService.formatByteSize(2048), '2.0 KB');
      expect(CloudStorageApkService.formatByteSize(5 * 1024 * 1024), '5.0 MB');
    });
  });

  group('AdminWebsiteAd model mapping', () {
    test('parses photo ad correctly without treating image as video', () {
      final ad = AdminWebsiteAd.fromMap({
        'id': 'ad_1',
        'title': 'PCM Ceiling Offer',
        'image_url': 'https://example.com/banner.jpg',
        'redirect_url': 'https://kurichiyarmatrimony.app',
        'is_active': true,
      });
      expect(ad.isVideo, isFalse);
      expect(ad.mediaUrl, 'https://example.com/banner.jpg');
    });

    test('parses video ad correctly', () {
      final ad = AdminWebsiteAd.fromMap({
        'id': 'ad_2',
        'title': 'PCM Showroom Video',
        'video_url': 'https://example.com/promo.mp4',
        'is_active': true,
      });
      expect(ad.isVideo, isTrue);
      expect(ad.mediaUrl, 'https://example.com/promo.mp4');
    });
  });

  group('Responsive layout overflow sanity', () {
    testWidgets('PostRegistrationPlatformPromptCard builds cleanly at 320px', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: SingleChildScrollView(
                child: PostRegistrationPlatformPromptCard(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('AdminWebPortalScreen renders unauthorized prompt at 320px cleanly', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: Size(320, 640)),
            child: AdminWebPortalScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      expect(find.text('Kurichiyar Admin Web'), findsOneWidget);
      expect(find.text('അഡ്മിൻ ലോഗിൻ ആവശ്യമാണ്'), findsOneWidget);
    });
  });
}
