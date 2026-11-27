import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import 'package:kurichiyar_matrimony/core/utils/photo_helper.dart';
import 'package:kurichiyar_matrimony/features/matching/controllers/matching_controller.dart';
import 'package:kurichiyar_matrimony/features/matching/widgets/match_profile_card.dart';
import 'package:kurichiyar_matrimony/core/widgets/universal_profile_card.dart';
import 'package:kurichiyar_matrimony/core/widgets/watermarked_image.dart';
import 'package:kurichiyar_matrimony/models/person_model.dart';

void main() {
  group('getSafePhotoUrl Fallback Keys Tests', () {
    const testUrl = 'https://firebasestorage.googleapis.com/v0/b/app/o/profile_photos%2Fuser1.jpg?alt=media';

    test('Resolves from photo_url key', () {
      final map = {'photo_url': testUrl};
      expect(getSafePhotoUrl(map), testUrl);
    });

    test('Resolves from photoUrl key', () {
      final map = {'photoUrl': testUrl};
      expect(getSafePhotoUrl(map), testUrl);
    });

    test('Resolves from profile_photo_url key (Firestore registration format)', () {
      final map = {'profile_photo_url': testUrl};
      expect(getSafePhotoUrl(map), testUrl);
    });

    test('Resolves from profilePhotoUrl key', () {
      final map = {'profilePhotoUrl': testUrl};
      expect(getSafePhotoUrl(map), testUrl);
    });

    test('Resolves from image_url and imageUrl keys', () {
      expect(getSafePhotoUrl({'image_url': testUrl}), testUrl);
      expect(getSafePhotoUrl({'imageUrl': testUrl}), testUrl);
    });

    test('Resolves from profile_image and profileImage keys', () {
      expect(getSafePhotoUrl({'profile_image': testUrl}), testUrl);
      expect(getSafePhotoUrl({'profileImage': testUrl}), testUrl);
    });

    test('Resolves from profile_photo and media_url keys', () {
      expect(getSafePhotoUrl({'profile_photo': testUrl}), testUrl);
      expect(getSafePhotoUrl({'media_url': testUrl}), testUrl);
    });

    test('Resolves from avatar_url and avatar keys', () {
      expect(getSafePhotoUrl({'avatar_url': testUrl}), testUrl);
      expect(getSafePhotoUrl({'avatar': testUrl}), testUrl);
    });

    test('Resolves from list keys (photos, photo_urls, additional_photos)', () {
      expect(getSafePhotoUrl({'photos': [testUrl]}), testUrl);
      expect(getSafePhotoUrl({'photo_urls': [testUrl]}), testUrl);
      expect(getSafePhotoUrl({'additional_photos': [testUrl]}), testUrl);
    });

    test('Filters out invalid and placeholder values (null, undefined, none, etc.)', () {
      final mapWithInvalids = {
        'photo_url': 'null',
        'photoUrl': 'undefined',
        'profile_photo_url': '',
        'image_url': 'none',
        'profile_image': testUrl, // valid fallback
      };
      expect(getSafePhotoUrl(mapWithInvalids), testUrl);
    });

    test('Strictly rejects local file paths (file://, /data/user/0/..., /storage/emulated/...) and falls back to cloud storage URL', () {
      final mapWithLocalPath = {
        'photo_url': '/data/user/0/com.kurichiyar.matrimony/cache/image_picker1234.jpg',
        'photoUrl': 'file:///storage/emulated/0/DCIM/Camera/photo.jpg',
        'profile_photo_url': testUrl, // valid Firebase Storage URL
      };
      expect(getSafePhotoUrl(mapWithLocalPath), testUrl);

      // When only local file paths exist, returns empty string rather than local path
      final mapOnlyLocal = {
        'photo_url': '/data/user/0/com.kurichiyar.matrimony/cache/image_picker1234.jpg',
        'profile_photo_url': 'file:///data/user/0/cache/photo.jpg',
      };
      expect(getSafePhotoUrl(mapOnlyLocal), '');
    });

    test('UserProfile.fromMap automatically resolves photoUrl using fallback keys', () {
      final rawFirestoreDoc = {
        'id': 'u101',
        'email': 'u101@test.com',
        'name': 'Priya Kurichiyan',
        'age': 24,
        'gender': 'female',
        'marital_status': 'never_married',
        // Note: photo_url is missing, but profile_photo_url is present!
        'profile_photo_url': testUrl,
        'mother_clan_id': 28,
        'mother_taravad': 'കാർക്കോടൻ തലക്കറ',
      };

      final profile = UserProfile.fromMap(rawFirestoreDoc);
      expect(profile.photoUrl, testUrl);
      expect(profile.safePhotoUrl, testUrl);
      expect(profile.getSafePhotoUrl(), testUrl);
    });
  });

  group('MatchProfileCard & UniversalProfileCard Photo Display Tests', () {
    const uploadedPhotoUrl = 'https://kurichiyarmatrimony.com/photos/bride_sample.jpg';

    setUp(() {
      final currentUser = UserProfile(
        id: 'current_me',
        email: 'me@kurichiyar.com',
        name: 'Logged-in User',
        age: 27,
        photoUrl: 'https://kurichiyarmatrimony.com/photos/groom_sample.jpg',
        gender: Gender.male,
        maritalStatus: MaritalStatus.first,
        motherClanId: 23,
        motherTharavadu: 'പുച്ചേരി ചായമിൽ',
        accountStatus: AccountStatus.approved,
      );
      MockData().updateCurrentUser(currentUser);
    });

    testWidgets('UniversalProfileCard renders WatermarkedImage with safe photo URL', (tester) async {
      // Candidate with profile_photo_url in rawProfileData
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: UniversalProfileCard(
                rawProfileData: {
                  'id': 'cand_1',
                  'name': 'Candidate One',
                  'age': 24,
                  'profile_photo_url': uploadedPhotoUrl,
                },
              ),
            ),
          ),
        ),
      );

      final watermarkedFinder = find.byType(WatermarkedImage);
      expect(watermarkedFinder, findsOneWidget);

      final watermarkedWidget = tester.widget<WatermarkedImage>(watermarkedFinder);
      expect(watermarkedWidget.imageUrl, uploadedPhotoUrl);
    });

    testWidgets('MatchProfileCard uses getSafePhotoUrl and renders uploaded photo', (tester) async {
      final controller = MatchingController();

      // Profile that had photo in fullLengthPhotoUrl or additionalPhotos instead of photoUrl
      final candidateProfile = UserProfile(
        id: 'cand_2',
        email: 'c2@test.com',
        name: 'Candidate Two',
        age: 23,
        photoUrl: '', // empty primary photoUrl
        fullLengthPhotoUrl: uploadedPhotoUrl, // stored in fullLengthPhotoUrl
        gender: Gender.female,
        maritalStatus: MaritalStatus.first,
        motherClanId: 28,
        motherTharavadu: 'കാർക്കോടൻ തലക്കറ',
        accountStatus: AccountStatus.approved,
      );

      // Verify static helper works
      expect(MatchProfileCard.getSafePhotoUrl(candidateProfile), uploadedPhotoUrl);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MatchProfileCard(
                profile: candidateProfile,
                controller: controller,
              ),
            ),
          ),
        ),
      );

      // Verify UniversalProfileCard received the safe photo URL
      final universalCardFinder = find.byType(UniversalProfileCard);
      expect(universalCardFinder, findsOneWidget);

      final watermarkedFinder = find.byType(WatermarkedImage);
      expect(watermarkedFinder, findsOneWidget);

      final watermarkedWidget = tester.widget<WatermarkedImage>(watermarkedFinder);
      expect(watermarkedWidget.imageUrl, uploadedPhotoUrl);
    });
  });

  group('Admin Sync & Schema Mapping Tests', () {
    const testPhoto = 'https://firebasestorage.googleapis.com/v0/b/app/o/user_approved.jpg?alt=media';

    test('UserProfile.fromMap falls back to additionalPhotos when photoUrl is missing', () {
      final doc = {
        'id': 'u202',
        'email': 'u202@test.com',
        'name': 'Test User',
        'gender': 'female',
        'marital_status': 'single',
        'additional_photos': [testPhoto],
      };
      final profile = UserProfile.fromMap(doc);
      expect(profile.photoUrl, testPhoto);
      expect(profile.getSafePhotoUrl(), testPhoto);
    });

    test('PersonModel.fromMap and toMap sync correctly with photoUrl and synonyms', () {
      final doc = {
        'id': 'person_1',
        'name': 'Balan',
        'profile_image': testPhoto,
        'tharavadu': 'ചീക്കല്ലൂർ',
      };
      final person = PersonModel.fromMap(doc);
      expect(person.photoUrl, testPhoto);
      final map = person.toMap();
      expect(map['photo_url'], testPhoto);
      expect(map['photoUrl'], testPhoto);
      expect(map['profile_image'], testPhoto);
    });

    test('StatusPost.fromMap extracts feedPhotoUrl and creatorPhotoUrl across synonyms', () {
      final postDoc = {
        'id': 'post_100',
        'creator_id': 'u100',
        'clan_id': 1,
        'content': 'Community update',
        'media_url': testPhoto,
        'creator_photo': testPhoto,
      };
      final post = StatusPost.fromMap(postDoc);
      expect(post.imageUrl, testPhoto);
      expect(post.creatorPhotoUrl, testPhoto);
    });

    test('Duck typing: getSafePhotoUrl extracts photo directly from PersonModel and StatusPost instances', () {
      final person = PersonModel(
        id: 'p1',
        name: 'Appu',
        photoUrl: testPhoto,
      );
      expect(getSafePhotoUrl(person), testPhoto);

      final post = StatusPost(
        id: 'post_200',
        creatorId: 'u200',
        clanId: 1,
        content: 'Test content',
        createdAt: DateTime.now(),
        feedPhotoUrl: testPhoto,
      );
      expect(getSafePhotoUrl(post), testPhoto);
    });

    test('Resolves relative Firebase Storage paths to full download URLs', () {
      const relativePath = 'profiles/profile_photos/user_abc.jpg';
      final resolved = resolveGsUrl(relativePath);
      expect(resolved.startsWith('https://firebasestorage.googleapis.com/v0/b/kurichya-matrimony.firebasestorage.app/o/'), isTrue);
      expect(resolved.contains('profiles%2Fprofile_photos%2Fuser_abc.jpg'), isTrue);
      expect(getSafePhotoUrl({'photo_url': relativePath}), resolved);
    });

    test('Resolves url, download_url, downloadUrl, and img_url synonyms', () {
      expect(getSafePhotoUrl({'url': testPhoto}), testPhoto);
      expect(getSafePhotoUrl({'download_url': testPhoto}), testPhoto);
      expect(getSafePhotoUrl({'downloadUrl': testPhoto}), testPhoto);
      expect(getSafePhotoUrl({'img_url': testPhoto}), testPhoto);
    });

    test('StatusItem.fromMap and toMap synchronize photo and image keys', () {
      final item = StatusItem.fromMap({
        'id': 'si_1',
        'user_id': 'u1',
        'content': 'hello',
        'photo_url': testPhoto,
      });
      expect(item.mediaUrl, testPhoto);
      expect(item.mediaType, 'photo');
      final map = item.toMap();
      expect(map['photo_url'], testPhoto);
      expect(map['image_url'], testPhoto);
    });

    test('resolveGsUrl repairs double-encoded %252F paths to valid single %2F', () {
      const doubleEncoded = 'https://firebasestorage.googleapis.com/v0/b/bucket/o/profiles%252Fuser_abc.jpg?alt=media';
      final repaired = resolveGsUrl(doubleEncoded);
      expect(repaired.contains('%252F'), isFalse);
      expect(repaired.contains('profiles%2Fuser_abc.jpg'), isTrue);
    });

    test('resolveGsUrl ensures alt=media query param exists on Firebase URLs', () {
      const urlWithoutMedia = 'https://firebasestorage.googleapis.com/v0/b/bucket/o/profiles%2Fuser_abc.jpg';
      final fixed = resolveGsUrl(urlWithoutMedia);
      expect(fixed.endsWith('?alt=media'), isTrue);
    });

    test('resolveGsUrl handles relative paths with query strings cleanly', () {
      const relWithQuery = 'profile_photos/user_abc.jpg?alt=media&token=sec_123';
      final resolved = resolveGsUrl(relWithQuery);
      expect(resolved.startsWith('https://firebasestorage.googleapis.com/v0/b/kurichya-matrimony.firebasestorage.app/o/'), isTrue);
      expect(resolved.contains('profile_photos%2Fuser_abc.jpg'), isTrue);
      expect(resolved.contains('%3Falt%3Dmedia'), isFalse);
      expect(resolved.contains('token=sec_123'), isTrue);
    });

    test('resolveGsUrl upgrades non-local http to https', () {
      const httpUrl = 'http://images.unsplash.com/photo-1544005313-94ddf0286df2';
      expect(resolveGsUrl(httpUrl).startsWith('https://'), isTrue);
    });

    test('getCommunityPortraitFallback returns empty string to prevent dummy stock photo display', () {
      final femaleUrl = getCommunityPortraitFallback(gender: Gender.female, id: 'user_female_1');
      final maleUrl = getCommunityPortraitFallback(gender: Gender.male, id: 'user_male_1');
      expect(femaleUrl, '');
      expect(maleUrl, '');
    });

    test('MockData getOrCreatePhotoUrl and top-level helper resolve valid photo URLs', () {
      final fromTopLevel = getOrCreatePhotoUrl({'photo_url': testPhoto});
      final fromInstance = MockData().getOrCreatePhotoUrl({'photo_url': testPhoto});
      final fallbackFromInstance = MockData().getOrCreatePhotoUrl({}, id: 'user_99', gender: Gender.female, fallback: 'https://custom.com/fallback.jpg');

      expect(fromTopLevel, testPhoto);
      expect(fromInstance, testPhoto);
      expect(fallbackFromInstance, 'https://custom.com/fallback.jpg');
    });

    test('UserProfile copyWith preserves and updates imageBytes and rawProfileData', () {
      final initial = UserProfile.guest();
      final testBytes = Uint8List.fromList([1, 2, 3, 4, 5]);
      final testRaw = {'custom_flag': true, 'age': 25};

      final updated = initial.copyWith(
        imageBytes: testBytes,
        rawProfileData: testRaw,
      );

      expect(updated.imageBytes, testBytes);
      expect(updated.rawProfileData, testRaw);
      expect(updated.photoBytes, testBytes);

      final serialized = updated.toMap();
      expect(serialized['imageBytes'], testBytes);
      expect(serialized['rawProfileData'], testRaw);

      final deserialized = UserProfile.fromJson(serialized);
      expect(deserialized.imageBytes, testBytes);
      expect(deserialized.rawProfileData?['custom_flag'], true);
    });
  });
}
