import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/utils/photo_helper.dart';
import 'package:kurichiyar_matrimony/core/services/local_cache_service.dart';
import 'package:kurichiyar_matrimony/core/widgets/watermarked_image.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Firestore Offline Persistence Configuration Tests', () {
    test('Settings supports persistenceEnabled and unlimited cache size', () {
      const settings = Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
      expect(settings.persistenceEnabled, isTrue);
      expect(settings.cacheSizeBytes, Settings.CACHE_SIZE_UNLIMITED);
    });
  });

  group('WatermarkedImage & Image Caching Offline Tests', () {
    const testImageUrl = 'https://firebasestorage.googleapis.com/v0/b/app/o/profile_photos%2Fuser1.jpg?alt=media';

    testWidgets('Empty or invalid imageUrl renders placeholder icon gracefully without crashing', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: WatermarkedImage(imageUrl: ''),
            ),
          ),
        ),
      );

      // Verify fallback icon is present
      expect(find.byIcon(Icons.person), findsOneWidget);
    });

    testWidgets('Valid imageUrl instantiates CachedNetworkImage for offline caching', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: WatermarkedImage(
                imageUrl: testImageUrl,
                watermarkText: 'KURICHIYAR MATRIMONY',
              ),
            ),
          ),
        ),
      );

      final cachedImageFinder = find.byType(CachedNetworkImage);
      expect(cachedImageFinder, findsOneWidget);

      final cachedImageWidget = tester.widget<CachedNetworkImage>(cachedImageFinder);
      expect(cachedImageWidget.imageUrl, testImageUrl);
      expect(cachedImageWidget.placeholder, isNotNull);
      expect(cachedImageWidget.errorWidget, isNotNull);
    });
  });

  group('getSafeImageProvider Tests', () {
    const validUrl = 'https://firebasestorage.googleapis.com/v0/b/app/o/user.jpg?alt=media';

    test('Returns fallback or null when input has no valid photo URL', () {
      expect(getSafeImageProvider(''), isNull);
      expect(getSafeImageProvider({'photo_url': ''}), isNull);
      expect(getSafeImageProvider({'photo_url': 'invalid_path'}), isNull);

      const fallbackProvider = AssetImage('assets/images/placeholder.png');
      expect(getSafeImageProvider('', fallback: fallbackProvider), fallbackProvider);
    });

    test('Returns AssetImage when URL starts with assets/', () {
      final provider = getSafeImageProvider('assets/images/user.png');
      expect(provider, isA<AssetImage>());
      expect((provider as AssetImage).assetName, 'assets/images/user.png');
    });

    test('Returns CachedNetworkImageProvider for network URLs', () {
      final provider = getSafeImageProvider(validUrl);
      expect(provider, isA<CachedNetworkImageProvider>());
      expect((provider as CachedNetworkImageProvider).url, validUrl);
    });

    test('Extracts photo URL from UserProfile and returns CachedNetworkImageProvider', () {
      final profile = UserProfile.fromMap({
        'id': 'u1',
        'name': 'Test User',
        'profile_photo_url': validUrl,
      });
      final provider = getSafeImageProvider(profile);
      expect(provider, isA<CachedNetworkImageProvider>());
      expect((provider as CachedNetworkImageProvider).url, validUrl);
    });
  });

  group('LocalCacheService Offline Persistence & TTL Fallback Tests', () {
    late Directory tempDir;

    setUpAll(() async {
      tempDir = await Directory.systemTemp.createTemp('hive_offline_test_');
      Hive.init(tempDir.path);
      await LocalCacheService.instance.initialize(isTest: true);
    });

    tearDownAll(() async {
      await Hive.close();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('Caches and retrieves user profile, honoring allowExpiredFallback', () async {
      final testProfileData = {
        'id': 'offline_user_1',
        'name': 'Raman Kurichiyan',
        'age': 28,
        'gender': 'male',
        'mother_taravad': 'ചെട്ടിയാർക്കണ്ടി',
      };

      await LocalCacheService.instance.cacheUserProfile('offline_user_1', testProfileData);

      // Fresh cache retrieval
      final fresh = LocalCacheService.instance.getCachedUserProfile('offline_user_1');
      expect(fresh, isNotNull);
      expect(fresh!['name'], 'Raman Kurichiyan');

      // Zero-duration TTL simulates expired cache
      final expiredStrict = LocalCacheService.instance.getCachedUserProfile(
        'offline_user_1',
        ttl: Duration.zero,
        allowExpiredFallback: false,
      );
      expect(expiredStrict, isNull);

      // In offline mode with allowExpiredFallback: true, expired cached data is safely returned
      final expiredFallback = LocalCacheService.instance.getCachedUserProfile(
        'offline_user_1',
        ttl: Duration.zero,
        allowExpiredFallback: true,
      );
      expect(expiredFallback, isNotNull);
      expect(expiredFallback!['name'], 'Raman Kurichiyan');
    });

    test('Caches and retrieves matches list, supporting offline fallback', () async {
      final testMatches = [
        {
          'id': 'match_1',
          'name': 'Candidate One',
          'age': 24,
          'gender': 'female',
          'mother_taravad': 'പുച്ചേരി',
        },
        {
          'id': 'match_2',
          'name': 'Candidate Two',
          'age': 25,
          'gender': 'female',
          'mother_taravad': 'കാർക്കോടൻ',
        },
      ];

      await LocalCacheService.instance.cacheMatchesList(testMatches);

      // Retrieve fresh matches
      final freshMatches = LocalCacheService.instance.getCachedMatchesList();
      expect(freshMatches.length, 2);
      expect(freshMatches.first['name'], 'Candidate One');

      // Expired without fallback -> empty
      final expiredStrict = LocalCacheService.instance.getCachedMatchesList(
        ttl: Duration.zero,
        allowExpiredFallback: false,
      );
      expect(expiredStrict, isEmpty);

      // Expired with fallback -> returns previously cached matches so screen is never empty
      final expiredOffline = LocalCacheService.instance.getCachedMatchesList(
        ttl: Duration.zero,
        allowExpiredFallback: true,
      );
      expect(expiredOffline.length, 2);
      expect(expiredOffline.first['id'], 'match_1');
    });

    test('Caches profiles list and retrieves with offline fallback', () async {
      final profiles = [
        {
          'id': 'p_101',
          'name': 'Profile 101',
          'age': 26,
        },
        {
          'id': 'p_102',
          'name': 'Profile 102',
          'age': 27,
        },
      ];

      await LocalCacheService.instance.cacheProfilesList(profiles);

      final cachedList = LocalCacheService.instance.getCachedProfilesList(
        ttl: Duration.zero,
        allowExpiredFallback: true,
      );
      expect(cachedList.any((p) => p['id'] == 'p_101'), isTrue);
    });

    test('Caches announcements and retrieves with offline fallback', () async {
      final announcements = [
        {'id': 'a1', 'title': 'Samudayam Gathering'},
      ];

      await LocalCacheService.instance.cacheAnnouncements(announcements);

      final retrieved = LocalCacheService.instance.getCachedAnnouncements(
        ttl: Duration.zero,
        allowExpiredFallback: true,
      );
      expect(retrieved, isNotNull);
      expect(retrieved!.first['title'], 'Samudayam Gathering');
    });
  });
}
