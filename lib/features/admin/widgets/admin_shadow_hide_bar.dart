import 'package:flutter/material.dart';
import '../../../core/services/admin_profile_approval_service.dart';
import 'admin_shadow_viewer_dialog.dart';

/// Control bar rendering Public / Selected Only toggle and Allowed Viewers list manager.
class AdminShadowHideBar extends StatelessWidget {
  final String docId, name, visibilityMode;
  final List<String> allowedViewerUids;
  final bool isProcessing;
  final VoidCallback onStateChanged;

  const AdminShadowHideBar({
    super.key,
    required this.docId,
    required this.name,
    required this.visibilityMode,
    required this.allowedViewerUids,
    required this.isProcessing,
    required this.onStateChanged,
  });

  Future<void> _toggleVisibility(BuildContext context) async {
    final nextMode = visibilityMode == 'selected_only' ? 'public' : 'selected_only';
    final ok = await AdminProfileApprovalService.setVisibilityMode(
      emailUid: docId,
      mode: nextMode,
    );
    if (ok) {
      onStateChanged();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('$name visibility set to ${nextMode.toUpperCase()}.'),
          backgroundColor: const Color(0xFF0F172A),
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isSelectedOnly = visibilityMode == 'selected_only';
    final Color badgeColor = isSelectedOnly ? const Color(0xFFD97706) : const Color(0xFF2563EB);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: isProcessing ? null : () => _toggleVisibility(context),
              icon: Icon(
                isSelectedOnly ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                size: 15,
                color: badgeColor,
              ),
              label: Text(
                isSelectedOnly ? 'Selected Only (Shadow Hide)' : 'Public Visibility',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: badgeColor),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: isSelectedOnly ? const Color(0xFFFEF3C7) : const Color(0xFFEFF6FF),
                side: BorderSide(color: badgeColor),
                padding: const EdgeInsets.symmetric(vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: isProcessing
                ? null
                : () => AdminShadowViewerDialog.show(
                      context: context,
                      docId: docId,
                      name: name,
                      currentList: allowedViewerUids,
                      onChanged: onStateChanged,
                    ),
            icon: const Icon(Icons.people_alt_rounded, size: 15, color: Color(0xFF475569)),
            label: Text('Allowed Viewers (${allowedViewerUids.length})',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            ),
          ),
        ],
      ),
    );
  }
}
