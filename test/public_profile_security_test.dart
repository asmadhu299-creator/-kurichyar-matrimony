import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/models/user_profile.dart';
import 'package:kurichiyar_matrimony/core/services/profile_approval_filter_helper.dart';

void main() {
  test('public profile view supports browsing without private contact fields', () {
    final view = <String, dynamic>{
      'id': 'auth-uid',
      'uid': 'auth-uid',
      'name': 'Anu',
      'age': 25,
      'gender': 'female',
      'tharavadu_name': 'Muttil',
      'is_approved': true,
      'approval_status': 'approved',
      'status': 'approved',
      'role': 'member',
    };
    expect(ProfileApprovalFilterHelper.isApprovedPublicProfile(view), isTrue);
    final profile = UserProfile.fromMap(view);
    expect(profile.id, 'auth-uid');
    expect(profile.name, 'Anu');
    expect(profile.email, isEmpty);
    expect(profile.phone, isEmpty);
  });
}
