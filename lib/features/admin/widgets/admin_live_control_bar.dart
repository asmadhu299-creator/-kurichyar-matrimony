import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/services/admin_profile_approval_service.dart';

/// Control bar rendering the 4 live buttons (`Main`, `Pending`, `Guest`, `Blocked`).
class AdminLiveControlBar extends StatelessWidget {
  final UserProfile profile;
  final String docId, activeMode;
  final bool isProcessing;
  final VoidCallback onStateChanged;

  const AdminLiveControlBar({
    super.key,
    required this.profile,
    required this.docId,
    required this.activeMode,
    required this.isProcessing,
    required this.onStateChanged,
  });

  Future<void> _setMode(BuildContext context, String mode) async {
    if (isProcessing) return;
    try {
      final ok = await AdminProfileApprovalService.setLiveScreen(
        emailUid: docId,
        targetMode: mode,
        profile: profile,
      );
      if (!ok) throw Exception('Failed');
      onStateChanged();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${profile.fullName} moved to $mode mode.'),
          backgroundColor: const Color(0xFF00154F),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Live Screen Control:',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
          const SizedBox(height: 6),
          Row(children: [
            _btn(context, 'Main', 'main', const Color(0xFF16A34A)),
            const SizedBox(width: 6),
            _btn(context, 'Pending', 'pending', Colors.amber.shade800),
            const SizedBox(width: 6),
            _btn(context, 'Guest', 'guest', const Color(0xFF0284C7)),
            const SizedBox(width: 6),
            _btn(context, 'Blocked', 'blocked', const Color(0xFFDC2626)),
          ]),
        ],
      ),
    );
  }

  Widget _btn(BuildContext ctx, String label, String mode, Color color) {
    final bool isActive = activeMode.toLowerCase().trim() == mode;
    return Expanded(
      child: SizedBox(
        height: 32,
        child: ElevatedButton(
          onPressed: isProcessing ? null : () => _setMode(ctx, mode),
          style: ElevatedButton.styleFrom(
            backgroundColor: isActive ? color : color.withValues(alpha: 0.12),
            foregroundColor: isActive ? Colors.white : color,
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
              side: BorderSide(color: color, width: isActive ? 1.5 : 1.0),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, style: TextStyle(fontSize: 11, fontWeight: isActive ? FontWeight.bold : FontWeight.w600)),
          ),
        ),
      ),
    );
  }
}
