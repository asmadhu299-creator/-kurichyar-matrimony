import '../enums.dart';
import 'user_profile_parse_helpers.dart';

/// Fault-tolerant AccountStatus resolution across old and new registration schemas.
AccountStatus parseAccountStatusSafe(Map<String, dynamic> row) {
  final tokens = [
    row['account_status'],
    row['accountStatus'],
    row['approval_status'],
    row['approvalStatus'],
    row['registration_status'],
    row['registrationStatus'],
    row['verification_status'],
    row['verificationStatus'],
    row['status'],
  ].map((e) => (e ?? '').toString().toLowerCase().trim()).where((s) => s.isNotEmpty).toList();

  if (row['is_banned'] == true || row['isBanned'] == true || row['is_blocked'] == true || row['isBlocked'] == true || tokens.contains('banned')) {
    return AccountStatus.banned;
  }
  if (tokens.any((s) => s == 'rejected' || s == 'denied' || s == 'declined')) return AccountStatus.rejected;
  if (tokens.any((s) => s == 'agentreview' || s == 'agent_review')) return AccountStatus.agentReview;
  if (tokens.any((s) => s == 'adminreview' || s == 'admin_review' || s == 'pending_admin_review')) {
    return AccountStatus.adminReview;
  }
  if (tokens.any((s) => s == 'pending' || s == 'submitted' || s == 'under_verification' || s == 'pending_approval' || s == 'verification_pending')) {
    return AccountStatus.pending;
  }
  final bool flagApproved = UserProfileParseHelpers.parseBool(row['is_approved']) ||
      UserProfileParseHelpers.parseBool(row['isApproved']) ||
      UserProfileParseHelpers.parseBool(row['admin_approved']) ||
      UserProfileParseHelpers.parseBool(row['approved']);
  if (flagApproved || tokens.any((s) => s == 'approved' || s == 'active' || s == 'live' || s == 'verified')) {
    return AccountStatus.approved;
  }
  return AccountStatus.pending;
}
