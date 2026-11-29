import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/features/agent_dashboard/agent_clients_tab.dart';
import 'package:kurichiyar_matrimony/features/agent_dashboard/agent_dashboard_shell.dart';
import 'package:kurichiyar_matrimony/features/agent_dashboard/forwarded_profiles_tab.dart';
import 'package:kurichiyar_matrimony/features/agent_dashboard/review_queue_tab.dart';
import 'package:kurichiyar_matrimony/features/agent_dashboard/services/admin_profile_filter_helper.dart';
import 'package:kurichiyar_matrimony/features/agent_dashboard/services/admin_profile_merge_helper.dart';
import 'package:kurichiyar_matrimony/features/agent_dashboard/services/admin_queue_service.dart';
import 'package:kurichiyar_matrimony/features/agent_dashboard/widgets/agent_client_card.dart';

void main() {
  test('UserProfile.fromMap handles legacy string bools, Timestamps, and ACTIVE status without dropping', () {
    final legacyRow = <String, dynamic>{
      'id': 'legacy_uid_1',
      'email': '  OLD.Member@Example.COM ',
      'candidateName': 'രാജേഷ് കുമാർ',
      'status': 'ACTIVE',
      'is_approved': 'true',
      'pref_joint_family': 'yes',
      'pref_relocate': 'true',
      'created_at': Timestamp.fromDate(DateTime(2025, 1, 10)),
      'pending_profile_edits': <Object?, Object?>{'job': 'Teacher'},
    };

    final profile = UserProfile.fromMap(legacyRow);
    expect(profile.name, 'രാജേഷ് കുമാർ');
    expect(profile.email, 'old.member@example.com');
    expect(profile.accountStatus, AccountStatus.approved);
    expect(profile.isApproved, isTrue);
    expect(profile.familyDetails.prefJointFamily, isTrue);
    expect(profile.familyDetails.prefRelocate, isTrue);
  });

  test('AdminProfileMergeHelper merges old & new docs by normalized email without dropping photo-less pending users', () {
    final stubOldDoc = <String, dynamic>{
      'id': 'uid_new_1',
      'email': 'Madhu@Example.com',
      'phone': '9876543210',
      'status': 'PENDING',
    };
    final newSubmission = <String, dynamic>{
      'id': 'madhu@example.com',
      'email': '  madhu@example.com ',
      'full_name': 'MADHUSUDHAN A S',
      'approval_status': 'pending',
      'account_status': 'pending',
      'is_approved': false,
      // No HTTP photo yet -> must STILL appear in Admin review queue!
    };

    final merged = AdminProfileMergeHelper.mergeAndParseDocs([stubOldDoc, newSubmission]);
    expect(merged.length, 1);
    expect(merged.first.name, 'MADHUSUDHAN A S');
    expect(merged.first.email, 'madhu@example.com');
    expect(
      AdminProfileFilterHelper.matchesFilter(merged.first, isAdmin: true, forwardedOnly: false),
      isTrue,
    );
    expect(
      AdminProfileFilterHelper.matchesFilter(merged.first, isAdmin: true, forwardedOnly: false, includeAll: true),
      isTrue,
    );
  });

  test('Forwarded/Approved filter includes old approved profiles and compiles all Admin tabs', () {
    final oldApproved = AdminProfileMergeHelper.parseSafely({
      'id': 'old_1',
      'email': 'old.ok@example.com',
      'full_name': 'അനിത',
      'status': 'APPROVED',
      'is_approved': true,
    });
    expect(
      AdminProfileFilterHelper.matchesFilter(oldApproved, isAdmin: true, forwardedOnly: true),
      isTrue,
    );
    expect(AgentDashboardShell, isNotNull);
    expect(ReviewQueueTab, isNotNull);
    expect(ForwardedProfilesTab, isNotNull);
    expect(AgentClientsTab, isNotNull);
    expect(AgentClientCard, isNotNull);
    expect(AdminQueueService, isNotNull);
  });
}
