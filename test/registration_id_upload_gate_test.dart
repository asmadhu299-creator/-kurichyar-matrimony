import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/services/app_image_picker.dart';
import 'package:kurichiyar_matrimony/features/registration/services/registration_id_storage_helper.dart';

void main() {
  group('Step 7 registration ID upload guest gate', () {
    test('blocks post-registration guest when context is passed by default', () {
      expect(
        AppImagePicker.shouldBlockGuestUpload(
          hasContext: true,
          bypassGuestRestriction: false,
          isGuestOverride: true,
        ),
        isTrue,
      );
    });

    test('allows Step 7 ID capture/pick when bypassGuestRestriction is true', () {
      expect(
        AppImagePicker.shouldBlockGuestUpload(
          hasContext: true,
          bypassGuestRestriction: true,
          isGuestOverride: true,
        ),
        isFalse,
      );
    });

    test('allows signed-in members and contextless pickers', () {
      expect(
        AppImagePicker.shouldBlockGuestUpload(
          hasContext: true,
          bypassGuestRestriction: false,
          isGuestOverride: false,
        ),
        isFalse,
      );
      expect(
        AppImagePicker.shouldBlockGuestUpload(
          hasContext: false,
          bypassGuestRestriction: false,
          isGuestOverride: true,
        ),
        isFalse,
      );
    });
  });

  group('RegistrationIdStorageHelper.buildStoragePath', () {
    test('scopes identity uploads under user_identity_documents/<uid>/', () {
      final path = RegistrationIdStorageHelper.buildStoragePath(
        ownerUid: ' user_123 ',
        fileName: ' 1700000000_id_doc.jpg ',
      );
      expect(path, 'user_identity_documents/user_123/1700000000_id_doc.jpg');
    });

    test('handles empty ownerUid cleanly without leaking document details', () {
      final path = RegistrationIdStorageHelper.buildStoragePath(
        ownerUid: '  ',
        fileName: 'doc_sample.jpg',
      );
      expect(path, 'user_identity_documents/doc_sample.jpg');
    });
  });
}
