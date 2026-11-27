import 'package:flutter_test/flutter_test.dart';

bool isDocumentApproved(Map<String, dynamic> data) {
  // 1. Boolean approval flags
  final bool isApprovedBool = data['isApproved'] == true ||
      data['isApproved']?.toString().toLowerCase() == 'true' ||
      data['isApproved'] == 1 ||
      data['is_approved'] == true ||
      data['is_approved']?.toString().toLowerCase() == 'true' ||
      data['is_approved'] == 1 ||
      data['admin_approved'] == true ||
      data['approved'] == true ||
      data['verified'] == true;

  if (isApprovedBool) return true;

  // 2. String status values
  final rawStatus = (data['approval_status'] ??
          data['approvalStatus'] ??
          data['status'] ??
          data['registration_status'] ??
          data['account_status'] ??
          '')
      .toString()
      .toLowerCase()
      .trim();

  return rawStatus == 'approved' ||
      rawStatus == 'verified' ||
      rawStatus == 'live' ||
      rawStatus == 'active';
}

void main() {
  group('Verification Pending Screen Approval Logic Tests', () {
    test('Evaluates isApproved boolean variations', () {
      expect(isDocumentApproved({'isApproved': true}), isTrue);
      expect(isDocumentApproved({'isApproved': 'true'}), isTrue);
      expect(isDocumentApproved({'is_approved': true}), isTrue);
      expect(isDocumentApproved({'is_approved': 'true'}), isTrue);
      expect(isDocumentApproved({'admin_approved': true}), isTrue);
      expect(isDocumentApproved({'approved': true}), isTrue);
      expect(isDocumentApproved({'verified': true}), isTrue);
    });

    test('Evaluates status string variations', () {
      expect(isDocumentApproved({'status': 'approved'}), isTrue);
      expect(isDocumentApproved({'status': 'APPROVED'}), isTrue);
      expect(isDocumentApproved({'approval_status': 'APPROVED'}), isTrue);
      expect(isDocumentApproved({'approval_status': 'approved'}), isTrue);
      expect(isDocumentApproved({'approvalStatus': 'approved'}), isTrue);
      expect(isDocumentApproved({'account_status': 'APPROVED'}), isTrue);
      expect(isDocumentApproved({'registration_status': 'APPROVED'}), isTrue);
      expect(isDocumentApproved({'status': 'live'}), isTrue);
      expect(isDocumentApproved({'status': 'active'}), isTrue);
    });

    test('Evaluates unapproved, null, and pending states cleanly', () {
      expect(isDocumentApproved({}), isFalse);
      expect(isDocumentApproved({'status': 'pending'}), isFalse);
      expect(isDocumentApproved({'approval_status': 'PENDING'}), isFalse);
      expect(isDocumentApproved({'is_approved': false}), isFalse);
      expect(isDocumentApproved({'status': 'rejected'}), isFalse);
      expect(isDocumentApproved({'approval_status': 'REJECTED'}), isFalse);
      expect(isDocumentApproved({'is_rejected': true}), isFalse);
    });
  });
}

