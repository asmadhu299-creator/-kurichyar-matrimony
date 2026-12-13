import 'package:flutter/material.dart';
import '../services/daily_call_limit_service.dart';

/// Reusable, overflow-safe dialogs for Paid Call Access and Daily 5-Minute Limit.
class CallUpgradePromptDialog {
  CallUpgradePromptDialog._();

  static Future<void> showPaidRequired(
    BuildContext context, {
    required String title,
    required String message,
  }) async {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.workspace_premium, color: Colors.amber, size: 26),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Text(message, style: const TextStyle(fontSize: 13.5, height: 1.45)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('പിന്നീട്'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              if (context.mounted) {
                Navigator.of(context).pushNamed('/subscription_plans');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF000080),
              foregroundColor: Colors.white,
            ),
            child: const Text('അപ്‌ഗ്രേഡ് ചെയ്യുക'),
          ),
        ],
      ),
    );
  }

  static Future<void> showDailyLimitReached(BuildContext context) async {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.timer_off_outlined, color: Colors.deepOrange, size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text('പ്രതിദിന പരിധി പൂർത്തിയായി', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        content: const SingleChildScrollView(
          child: Text(DailyCallLimitService.limitReachedMessageMl, style: TextStyle(fontSize: 13.5, height: 1.45)),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF000080),
              foregroundColor: Colors.white,
            ),
            child: const Text('ശരി (OK)'),
          ),
        ],
      ),
    );
  }
}
