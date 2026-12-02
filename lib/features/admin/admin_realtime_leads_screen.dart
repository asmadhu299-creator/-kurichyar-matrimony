import 'package:flutter/material.dart';
import 'admin_pending_approvals_screen.dart';

export 'admin_pending_approvals_screen.dart';

/// Realtime Leads / Approvals Screen for Admin Web and Mobile Dashboard.
class AdminRealtimeLeadsScreen extends StatelessWidget {
  final int streamLimit;
  const AdminRealtimeLeadsScreen({super.key, this.streamLimit = 50});

  @override
  Widget build(BuildContext context) {
    return AdminPendingApprovalsScreen(streamLimit: streamLimit);
  }
}
