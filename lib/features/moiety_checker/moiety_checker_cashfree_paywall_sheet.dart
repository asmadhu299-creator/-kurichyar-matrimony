import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/cashfree_payment_helper.dart';
import '../../core/utils/app_toast.dart';
import '../../core/utils/haptic_helper.dart';
import '../../core/services/profile_email_lookup_helper.dart';
import '../premium_packages/cashfree_service.dart';

/// Cashfree ₹15/year (365 days) Moiety Pass Paywall Sheet for Moiety Checker.
class MoietyCheckerCashfreePaywallSheet extends StatefulWidget {
  final VoidCallback? onPaymentSuccess;
  const MoietyCheckerCashfreePaywallSheet({super.key, this.onPaymentSuccess});

  static Future<void> show(BuildContext context, {VoidCallback? onPaymentSuccess}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MoietyCheckerCashfreePaywallSheet(onPaymentSuccess: onPaymentSuccess),
    );
  }

  @override
  State<MoietyCheckerCashfreePaywallSheet> createState() =>
      _MoietyCheckerCashfreePaywallSheetState();
}

class _MoietyCheckerCashfreePaywallSheetState
    extends State<MoietyCheckerCashfreePaywallSheet> {
  bool _isProcessing = false;
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _startPayment() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    if (name.isEmpty || phone.length < 10) {
      AppToast.showError(context, 'പേരും സാധുവായ മൊബൈൽ നമ്പറും നൽകുക.');
      return;
    }
    setState(() => _isProcessing = true);
    HapticHelper.mediumImpact();

    final orderId = 'KM_MOIETY_PASS_${DateTime.now().millisecondsSinceEpoch}';
    final user = FirebaseAuth.instance.currentUser;
    final userId = user?.uid ?? 'user_${DateTime.now().millisecondsSinceEpoch}';

    final prefs = await SharedPreferences.getInstance();
    final rawEmail = user?.email ??
        prefs.getString('pending_user_email') ??
        prefs.getString('auth_user_email');
    final email = ProfileEmailLookupHelper.normalizeEmail(rawEmail);
    final cleanEmail = email.isNotEmpty ? email : '${phone.replaceAll(RegExp(r'\D'), '')}@kurichiyarmatrimony.in';

    try {
      if (!mounted) return;
      await CashfreeService().startPayment(
        context: context,
        orderId: orderId,
        orderAmount: 25.0,
        customerId: userId,
        customerPhone: phone,
        customerName: name,
        customerEmail: cleanEmail,
        planName: '1 Year Moiety Checker Pass',
        tierName: 'MoietyPass',
        durationMonths: 12,
        onSuccess: () async {
          try {
            final passUntilIso = DateTime.now().add(const Duration(days: 365)).toIso8601String();
            final passData = {
              'moiety_pass_active': true,
              'moiety_pass_until': passUntilIso,
              'moiety_pass_order_id': orderId,
              'updated_at': FieldValue.serverTimestamp(),
            };

            if (user?.uid != null && user!.uid.isNotEmpty) {
              await FirebaseFirestore.instance.collection('users').doc(user.uid).set(passData, SetOptions(merge: true));
              await FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(user.uid).set(passData, SetOptions(merge: true));
            }
            if (cleanEmail.isNotEmpty) {
              await FirebaseFirestore.instance.collection('users').doc(cleanEmail).set(passData, SetOptions(merge: true));
              await FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(cleanEmail).set(passData, SetOptions(merge: true));
              await FirebaseFirestore.instance.collection('approved_emails').doc(cleanEmail).set(passData, SetOptions(merge: true));
            }

            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('moiety_pass_active', true);
            await prefs.setString('moiety_pass_until', passUntilIso);
          } catch (e) {
            debugPrint('Error saving moiety pass record: $e');
          }

          if (!mounted) return;
          setState(() => _isProcessing = false);
          Navigator.pop(context);
          AppToast.showSuccess(context, '1 വർഷത്തെ പൊരുത്ത പരിശോധനാ പാസ്സ് വിജയകരമായി സജീവമാക്കി!');
          widget.onPaymentSuccess?.call();
        },
        onFailure: (err) {
          if (!mounted) return;
          setState(() => _isProcessing = false);
          AppToast.showError(
            context,
            CashfreePaymentHelper.toMalayalamErrorMessage(err),
          );
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        AppToast.showError(
          context,
          CashfreePaymentHelper.toMalayalamErrorMessage(e.toString()),
        );
      }
    } finally {
      Future.delayed(const Duration(seconds: 10), () {
        if (mounted && _isProcessing) {
          setState(() => _isProcessing = false);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        top: 24, left: 24, right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.star, color: Color(0xFF5C3E00), size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'പൊരുത്ത ചെക്കർ - 1 വർഷത്തെ പാസ്സ്',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF5C3E00),
                      ),
                    ),
                    Text(
                      '₹25 മാത്രം • 365 ദിവസങ്ങൾ അൺലോക്ക് ചെയ്യാം',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameController,
            decoration: InputDecoration(
              labelText: 'നിങ്ങളുടെ പേര് *',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'മൊബൈൽ നമ്പർ *',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _isProcessing ? null : _startPayment,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF000080),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              _isProcessing ? 'പ്രോസസ്സ് ചെയ്യുന്നു...' : '₹25 അടച്ച് അൺലോക്ക് ചെയ്യുക (Cashfree)',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}
