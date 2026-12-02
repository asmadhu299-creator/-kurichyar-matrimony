enum RegisteredCategory {
  none,
  matrimonial,
  agent,
  familyTree,
  admin,
}

class UserRegistrationResult {
  final bool isRegistered;
  final RegisteredCategory category;
  final String status;
  final Map<String, dynamic>? data;
  final String? effectiveUid;

  const UserRegistrationResult({
    required this.isRegistered,
    required this.category,
    required this.status,
    this.data,
    this.effectiveUid,
  });

  bool get isApproved =>
      status == 'approved' || status == 'live' || status == 'verified';
  bool get isPending =>
      status == 'pending' ||
      status == 'adminreview' ||
      status == 'agentreview';
  bool get isRejected => status == 'rejected';
  bool get isUnregistered => !isRegistered || status == 'unregistered';
}
