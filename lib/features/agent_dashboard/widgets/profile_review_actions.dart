import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/services/admin_profile_approval_service.dart';
import '../../../core/services/admin_profile_delete_coordinator.dart';
import '../../../core/utils/mock_data.dart';
import '../../profile_detail/profile_detail_page.dart';

/// Modular Admin / Agent approve, edit, and delete action controls for ProfileReviewCard.
class ProfileReviewActions extends StatelessWidget {
  final UserProfile profile;
  final bool isAdmin;
  const ProfileReviewActions({super.key, required this.profile, required this.isAdmin});

  Future<bool> _ask(BuildContext context, String title, String msg, String okLabel, Color color) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(msg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(okLabel),
          ),
        ],
      ),
    );
    return res == true;
  }

  Future<void> _handleApprove(BuildContext context) async {
    final ok = await _ask(
      context,
      isAdmin ? 'Confirm Admin Approval' : 'Confirm Verification',
      isAdmin
          ? 'Approve this profile now? It becomes ACTIVE across all records and Guest/Public Hub.'
          : 'Forward this verified profile to Central Admin for final activation?',
      isAdmin ? 'Approve & Activate' : 'Confirm Forward',
      Colors.green,
    );
    if (!ok || !context.mounted) return;
    if (isAdmin) {
      await AdminProfileApprovalService.approveProfile(profile: profile);
    } else {
      MockData().agentForwardProfile(profile.id);
    }
    if (!context.mounted) return;
    Navigator.pop(context, true);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(isAdmin ? 'Profile successfully approved and activated' : 'Profile successfully forwarded to Central Admin'),
    ));
  }

  Future<void> _handleDelete(BuildContext context) async {
    final ok = await _ask(
      context,
      'പ്രൊഫൈൽ സ്ഥിരമായി നീക്കം ചെയ്യണോ?',
      '${profile.name} (${profile.email}) എന്ന പ്രൊഫൈലും ഇമെയിൽ ലുക്കപ്പും ലോക്കൽ കാഷും പൂർണ്ണമായി ഡിലീറ്റ് ചെയ്യും. തുടരണോ?',
      'Delete Permanently',
      Colors.red.shade700,
    );
    if (!ok || !context.mounted) return;
    await AdminProfileDeleteCoordinator.deleteProfileCompletely(userId: profile.id, email: profile.email);
    if (!context.mounted) return;
    Navigator.pop(context, true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('പ്രൊഫൈലും കാഷും പൂർണ്ണമായി നീക്കം ചെയ്തു.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          icon: Icon(isAdmin ? Icons.check_circle : Icons.verified_user),
          label: Text(isAdmin ? 'Approve & Activate Profile' : 'Verify & Forward to Admin'),
          style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade700, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16)),
          onPressed: () => _handleApprove(context),
        ),
        if (isAdmin) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.edit_note, color: Color(0xFF000080)),
            label: const Text('Edit Kinship / Tharavadu & Age'),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileDetailPage(profileId: profile.id))),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: Icon(Icons.delete_forever_outlined, color: Colors.red.shade700),
            label: Text('Delete Profile (നീക്കം ചെയ്യുക)', style: TextStyle(color: Colors.red.shade700)),
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), side: BorderSide(color: Colors.red.shade400)),
            onPressed: () => _handleDelete(context),
          ),
        ],
      ],
    );
  }
}
