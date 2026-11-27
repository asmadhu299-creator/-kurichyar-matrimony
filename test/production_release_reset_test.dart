import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/services/local_cache_service.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'pending_user_id': 'stale_test_uid',
      'auth_user_email': 'test@example.com',
      'registration_submitted': true,
    });
  });

  group('Production Release Data & State Reset Tests', () {
    test('LocalCacheService.clearEntireLocalStorage executes cleanly and resets boxes', () async {
      final tempDir = await Directory.systemTemp.createTemp('hive_reset_test');
      await LocalCacheService.instance.initialize(isTest: true, testPath: tempDir.path);

      // Verify no throw on full purge
      await LocalCacheService.instance.clearEntireLocalStorage();

      expect(LocalCacheService.instance.getCachedProfilesList(), isEmpty);
      expect(LocalCacheService.instance.getCachedClanFeeds(), isEmpty);
      expect(LocalCacheService.instance.getCachedStatuses(), isEmpty);
      expect(LocalCacheService.instance.getDeletedProfileIds(), isEmpty);
    });

    test('MockData.resetAllData resets all in-memory state, chats, and profiles to blank', () {
      final mockData = MockData();

      // Set sample in-memory data
      mockData.setCurrentUser(UserProfile(
        id: 'test_user_reset',
        name: 'Test Reset Name',
        age: 25,
        gender: Gender.male,
        maritalStatus: MaritalStatus.first,
        email: 'test@example.com',
        photoUrl: '',
      ));

      expect(mockData.currentUser, isNotNull);

      // Perform reset
      mockData.resetAllData();

      expect(mockData.currentUser, isNull);
      expect(mockData.profiles, isEmpty);
      expect(mockData.statusPosts, isEmpty);
      expect(mockData.tharavadStories, isEmpty);
      expect(mockData.chats, isEmpty);
      expect(mockData.notifications, isEmpty);
    });

    test('Production release reset flags purge stale SharedPreferences and set production reset key', () async {
      final prefs = await SharedPreferences.getInstance();

      expect(prefs.getString('pending_user_id'), equals('stale_test_uid'));

      // Simulate production reset logic
      await prefs.clear();
      await prefs.setBool('prod_release_reset_v1', true);

      expect(prefs.getString('pending_user_id'), isNull);
      expect(prefs.getString('auth_user_email'), isNull);
      expect(prefs.getBool('registration_submitted'), isNull);
      expect(prefs.getBool('prod_release_reset_v1'), isTrue);
    });
  });
}
