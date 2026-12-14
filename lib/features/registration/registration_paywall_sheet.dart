import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/utils/app_toast.dart';
import '../../core/utils/haptic_helper.dart';

import '../../core/services/cashfree_payment_helper.dart';
import '../../core/services/payment_service.dart';

/// Official Cashfree Paywall Modal requiring payment verification prior to registration.
class RegistrationPaywallSheet extends StatefulWidget {
  final VoidCallback onPaymentVerified;
  final double amount;

  const RegistrationPaywallSheet({
    super.key,
    required this.onPaymentVerified,
    this.amount = 100.0,
  });

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onPaymentVerified,
    double amount = 100.0,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => RegistrationPaywallSheet(
        onPaymentVerified: onPaymentVerified,
        amount: amount,
      ),
    );
  }

  @override
  State<RegistrationPaywallSheet> createState() =>
      _RegistrationPaywallSheetState();
}

class _RegistrationPaywallSheetState extends State<RegistrationPaywallSheet> {
  bool _isProcessing = false;
  final TextEditingController _phoneController = TextEditingController();

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _processPayment() async {
    final phone = _phoneController.text.trim();
    if (phone.length < 10) {
      AppToast.showError(context, 'ദയവായി സാധുവായ 10 അക്ക മൊബൈൽ നമ്പർ നൽകുക.');
      return;
    }

    setState(() => _isProcessing = true);
    HapticHelper.mediumImpact();

    try {
      final user = FirebaseAuth.instance.currentUser;
      final userId =
          user?.uid ?? 'reg_${DateTime.now().millisecondsSinceEpoch}';

      final result = await PaymentService.instance.processPayment(
        context,
        PaymentParams(
          amount: widget.amount,
          purpose: 'Kurichiyar Matrimony Registration Fee',
          userId: userId,
          customerPhone: phone,
          customerName: user?.displayName ?? 'Community Member',
          customerEmail: user?.email ?? '$phone@kurichiyarmatrimony.in',
          orderIdPrefix: 'REG_FEE',
          showLoadingModal: true,
          showSuccessDialog: true,
          showFailureSnackbar: false,
          successTitle: 'രജിസ്ട്രേഷൻ ഫീസ് വിജയകരം! 🎉',
          successSubtitle:
              'Cashfree വഴി ₹${widget.amount.toInt()} വിജയകരമായി അടച്ചു.',
          onSuccess: (paymentResult) async {
            if (!mounted) return;
            setState(() => _isProcessing = false);
            HapticHelper.success();
            AppToast.showSuccess(
              context,
              '₹${widget.amount.toInt()} രജിസ്ട്രേഷൻ ഫീസ് വിജയകരമായി നൽകി!',
            );
            Navigator.pop(context);
            widget.onPaymentVerified();
          },
          onFailure: (errorMsg) {
            if (!mounted) return;
            setState(() => _isProcessing = false);
            HapticHelper.error();
            AppToast.showError(
              context,
              CashfreePaymentHelper.toMalayalamErrorMessage(errorMsg),
            );
          },
          onCancel: () {
            if (!mounted) return;
            setState(() => _isProcessing = false);
          },
        ),
      );

      if (!result.isSuccess && mounted) {
        setState(() => _isProcessing = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      HapticHelper.error();
      AppToast.showError(
        context,
        CashfreePaymentHelper.toMalayalamErrorMessage(e.toString()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        top: 24,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 45,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const CircleAvatar(
            radius: 36,
            backgroundColor: Color(0xFFFFFBEB),
            child: Icon(
              Icons.verified_user_rounded,
              size: 40,
              color: Color(0xFFD97706),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'കുറിച്ച്യർ മാട്രിമോണി ലൈഫ് ടൈം രജിസ്ട്രേഷൻ',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'ഒരു തവണ മാത്രം ₹${widget.amount.toInt()} നൽകി കുറിച്ച്യർ സമുദായ അംഗങ്ങൾക്കായുള്ള ആജീവനാന്ത അംഗത്വം നേടൂ.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Colors.grey),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'മൊബൈൽ നമ്പർ (Mobile Number)',
              prefixIcon: const Icon(Icons.phone_android),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _isProcessing ? null : _processPayment,
            icon: _isProcessing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.payment_rounded),
            label: Text(
              _isProcessing
                  ? 'പേയ്‌മെന്റ് ചെയ്യുന്നു...'
                  : '₹${widget.amount.toInt()} നൽകി രജിസ്ട്രേഷൻ തുടരുക (Pay ₹${widget.amount.toInt()})',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF8B0000),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
