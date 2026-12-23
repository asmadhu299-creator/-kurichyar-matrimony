import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';

/// Modular AppBar for Admin Support Chat with localized Open/Resolved status pill.
class AdminSupportAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AdminSupportAppBar({super.key, required this.thread});
  final DocumentReference<Map<String, dynamic>> thread;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(
        backgroundColor: const Color(0xFF12336B),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppStrings.of(context, 'adminSupport'),
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            Text(AppStrings.of(context, 'directHelp'),
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11)),
          ],
        ),
        actions: [
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: thread.snapshots(),
            builder: (ctx, snap) {
              final resolved = (snap.data?.data()?['status'] ?? 'open') == 'resolved';
              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: resolved ? Colors.green.shade700 : Colors.amber.shade700,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      AppStrings.of(ctx, resolved ? 'supportStatusResolved' : 'supportStatusOpen'),
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      );
}
