import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/in_app_plan_sync_service.dart';
import '../../core/services/profile_email_lookup_helper.dart';
import '../../core/utils/app_toast.dart';
import '../registration/public_hub_cashfree_paywall_sheet.dart';
import 'moiety_checker_cashfree_paywall_sheet.dart';

/// Payment History & Google Connect Modal Sheet displayed after 5 daily compatibility checks.
class MoietyCheckerPaymentHistorySheet extends StatefulWidget {
  final VoidCallback? onUnlocked;
  const MoietyCheckerPaymentHistorySheet({super.key, this.onUnlocked});

  static Future<void> show(BuildContext context, {VoidCallback? onUnlocked}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MoietyCheckerPaymentHistorySheet(onUnlocked: onUnlocked),
    );
  }

  @override
  State<MoietyCheckerPaymentHistorySheet> createState() =>
      _MoietyCheckerPaymentHistorySheetState();
}

class _MoietyCheckerPaymentHistorySheetState
    extends State<MoietyCheckerPaymentHistorySheet> {
  bool _isConnectingGoogle = false;

  Future<void> _handleGoogleConnect() async {
    setState(() => _isConnectingGoogle = true);
    try {
      final cred = await AuthService.instance.signInWithGoogle();
      final user = cred?.user ?? FirebaseAuth.instance.currentUser;
      if (user != null) {
        final email = ProfileEmailLookupHelper.normalizeEmail(user.email);
        final prefs = await SharedPreferences.getInstance();
        if (email.isNotEmpty) {
          await prefs.setString('auth_user_email', email);
          await prefs.setString('pending_user_email', email);
        }

        final entitlements = await InAppPlanSyncService.instance.resolveEntitlements();
        if (mounted) {
          setState(() {});
        }

        if (entitlements.hasUnlimitedMoietyChecker || entitlements.isAdFreeGuest) {
          if (mounted) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppStrings.of(context, 'googleConnectedRestored', args: {'email': email}),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                backgroundColor: const Color(0xFF15803D),
                duration: const Duration(seconds: 4),
              ),
            );
            Navigator.pop(context);
            widget.onUnlocked?.call();
          }
          return;
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppStrings.of(context, 'googleConnectedNoPass', args: {'email': email}),
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
                backgroundColor: Colors.blueGrey.shade800,
                duration: const Duration(seconds: 4),
              ),
            );
          }
        }
      } else {
        if (mounted) {
          AppToast.showError(context, AppStrings.of(context, 'googleSignInFailed'));
        }
      }
    } catch (_) {
      if (mounted) {
        AppToast.showError(context, AppStrings.of(context, 'googleSignInError'));
      }
    } finally {
      if (mounted) {
        setState(() => _isConnectingGoogle = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(user?.email);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        top: 20, left: 20, right: 20,
        bottom: MediaQuery.of(context).padding.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.amber.shade100, shape: BoxShape.circle),
                child: const Icon(Icons.lock_clock, color: Color(0xFFD97706), size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.of(context, 'dailyChecksLimit'),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF5C3E00)),
                    ),
                    Text(
                      AppStrings.of(context, 'unlimitedChecksHint'),
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Google Connect Action
          OutlinedButton.icon(
            onPressed: _isConnectingGoogle ? null : _handleGoogleConnect,
            icon: _isConnectingGoogle
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.g_mobiledata_rounded, size: 24, color: Color(0xFF000080)),
            label: Text(
              AppStrings.of(context, _isConnectingGoogle ? 'connecting' : 'googleConnectRestore'),
              style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF000080)),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFF000080)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 16),
          Text(AppStrings.of(context, 'paymentHistory'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
          const SizedBox(height: 8),
          // Payment History List Stream
          Container(
            constraints: const BoxConstraints(maxHeight: 140),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: (cleanEmail.isNotEmpty)
                  ? FirebaseFirestore.instance.collection('paywall_memberships').where('normalized_email', isEqualTo: cleanEmail).snapshots()
                  : FirebaseFirestore.instance.collection('paywall_memberships').where('user_id', isEqualTo: user?.uid ?? 'none').snapshots(),
              builder: (context, snapshot) {
                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Center(
                    child: Text('മുൻകാല പേയ്‌മെന്റ് റെക്കോർഡുകൾ ലഭ്യമല്ല.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  );
                }
                return ListView.builder(
                  shrinkWrap: true,
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data();
                    final status = (data['payment_status'] ?? 'PAID').toString();
                    final orderId = (data['order_id'] ?? docs[index].id).toString();
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: Text(orderId, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: status == 'PAID' ? Colors.green.shade100 : Colors.amber.shade100,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(status, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: status == 'PAID' ? Colors.green.shade800 : Colors.amber.shade900)),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          // Unlocks / Cashfree Buttons
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              PublicHubCashfreePaywallSheet.show(context, onPaymentSuccess: widget.onUnlocked);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF000080),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('₹99 - 1 വർഷ പരസ്യരഹിത + പൊരുത്ത പാസ്സ് (~~₹349~~)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () {
              Navigator.pop(context);
              MoietyCheckerCashfreePaywallSheet.show(context, onPaymentSuccess: widget.onUnlocked);
            },
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('₹25 - 1 വർഷ പൊരുത്ത പാസ്സ്', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
          ),
        ],
      ),
    );
  }
}
